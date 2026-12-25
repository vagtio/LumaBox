package tvbox.runtime;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileDescriptor;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.concurrent.SynchronousQueue;
import java.util.concurrent.ThreadFactory;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import org.json.JSONObject;

/**
 * macOS entry point: the desktop JVM runs as one long-lived child process and serves the same
 * requests iOS and tvOS send to {@link InProcessHost} over JNI, concurrently, so sources share
 * runtimes exactly as they do there. Commands arrive as JSON lines on stdin
 * ({@code {"id": ..., "input": {...}}}); each answer is written atomically to
 * {@code responses/<id>.json} under the directory given as the only argument.
 *
 * <p>Plugin output goes to stderr (as before). Two short protocol lines go to the original stdout so
 * the app can sleep until an answer is ready instead of polling the response directory: {@code READY}
 * after the host has started, and {@code DONE <id>} after a response file was written.
 */
public final class ProcessHost {
    private static final PrintStream SIGNALS = signals();
    private static final AtomicInteger WORKER_IDS = new AtomicInteger();

    private ProcessHost() {}

    private static PrintStream signals() {
        try {
            return new PrintStream(new FileOutputStream(FileDescriptor.out), true, StandardCharsets.UTF_8);
        } catch (Exception error) {
            throw new ExceptionInInitializerError(error);
        }
    }

    private static void signal(String line) {
        synchronized (SIGNALS) {
            SIGNALS.println(line);
            SIGNALS.flush();
        }
    }

    public static void main(String[] args) throws Exception {
        // Plugins print freely; stdout belongs to diagnostics, never to the protocol.
        System.setOut(System.err);
        File root = new File(args[0]);
        File responses = new File(root, "responses");
        responses.mkdirs();
        write(new File(root, "ready.json"), new JSONObject().put("ready", true).toString());
        // Reuse worker threads across requests instead of starting a new 8 MB-stack thread per request.
        int maximumWorkers = Math.max(16, Integer.getInteger("lumabox.workers", 128));
        ThreadPoolExecutor workers = new ThreadPoolExecutor(0, maximumWorkers, 60L, TimeUnit.SECONDS,
            new SynchronousQueue<>(), new ThreadFactory() {
                @Override public Thread newThread(Runnable runnable) {
                    // Plugin code recurses deeply; give each request the stack the Apple workers have.
                    Thread thread = new Thread(null, runnable, "Plugin request " + WORKER_IDS.incrementAndGet(), 8L << 20);
                    thread.setDaemon(true);
                    return thread;
                }
            });
        signal("READY");
        var reader = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        String line;
        while ((line = reader.readLine()) != null) {
            JSONObject command;
            try { command = new JSONObject(line); } catch (Exception malformed) { continue; }
            String id = command.optString("id");
            if (!id.matches("[A-Za-z0-9-]{1,80}")) continue;
            String input;
            try { input = command.getJSONObject("input").toString(); } catch (Exception malformed) { continue; }
            File response = new File(responses, id + ".json");
            try {
                workers.execute(() -> answer(response, id, input));
            } catch (java.util.concurrent.RejectedExecutionException full) {
                try { write(response, new JSONObject().put("error", "The plugin runtime is busy. Retry this source.").toString()); }
                catch (Throwable ignored) { }
                signal("DONE " + id);
            }
        }
        // stdin closed: the app quit or restarted the host. Spiders may hold non-daemon threads.
        Runtime.getRuntime().halt(0);
    }

    private static void answer(File response, String id, String input) {
        try {
            write(response, InProcessHost.request(input));
        } catch (Throwable error) {
            // The app waits for this file; never leave a request unanswered.
            error.printStackTrace(System.err);
            try { write(response, new JSONObject().put("error", "Plugin request failed: " + error).toString()); }
            catch (Throwable ignored) { }
        } finally {
            signal("DONE " + id);
        }
    }

    private static void write(File file, String text) throws Exception {
        var temporary = new File(file.getPath() + ".tmp").toPath();
        // Plugin output can hold lone UTF-16 surrogates; getBytes replaces them where writeString throws.
        Files.write(temporary, text.getBytes(StandardCharsets.UTF_8));
        Files.move(temporary, file.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
    }
}
