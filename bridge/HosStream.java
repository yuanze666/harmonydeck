import com.huawei.hosscrcpy.protocol.Scrcpy;
import com.huawei.hosscrcpy.protocol.ScrcpyServiceGrpc;

import io.grpc.ManagedChannel;
import io.grpc.netty.shaded.io.grpc.netty.NettyChannelBuilder;

import java.io.BufferedInputStream;
import java.io.BufferedOutputStream;
import java.io.BufferedReader;
import java.io.DataOutputStream;
import java.io.File;
import java.io.FileDescriptor;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.io.PrintStream;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.Iterator;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

/**
 * Local 60 fps H.264 bridge around the HOScrcpy component shipped with
 * DevEco Studio. Writes a magic header + length-prefixed Annex B access units
 * to stdout; all logs go to stderr.
 *
 * It also starts the uitest agent for low-latency touch injection. Input comes
 * from stdin as lines "D x y", "M x y" or "U x y"; the helper talks to the
 * agent over a local TCP fport instead of spawning `uinput` for every event.
 */
public final class HosStream {
    private static final String MAGIC = "HDEC0001";
    private static final String SO_RESOURCE =
            "/libscrcpy/libscrcpy_server_unix_6.8-20260801.z.so";
    private static final String AGENT_RESOURCE = "/uitest_agent_1.2.3.so";
    private static final String AGENT_MODULE = "com.ohos.devicetest.hypiumApiHelper";

    private static final class Agent {
        final Socket socket;
        final OutputStream out;
        final InputStream in;

        Agent(Socket socket) throws Exception {
            this.socket = socket;
            this.socket.setTcpNoDelay(true);
            this.socket.setSoTimeout(2000);
            this.out = socket.getOutputStream();
            this.in = new BufferedInputStream(socket.getInputStream());
        }
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.err.println("usage: HosStream <hdc> <serial> [port]");
            System.exit(2);
        }
        String hdc = args[0];
        String sn = args[1];
        int port = args.length > 2 ? Integer.parseInt(args[2]) : 5010;
        int frameRate = args.length > 3 ? Integer.parseInt(args[3]) : 120;
        int scale = args.length > 4 ? Integer.parseInt(args[4]) : 1;
        int bitRate = args.length > 5 ? Integer.parseInt(args[5]) : 41943040;
        int agentPort = 8012 + Math.floorMod(port, 300);

        // Keep stdout exclusively for binary frames.
        FileOutputStream rawOut = new FileOutputStream(FileDescriptor.out);
        System.setOut(new PrintStream(System.err, true));

        hdc(hdc, "-t", sn, "shell",
                "for p in $(pidof uitest 2>/dev/null); do kill -9 $p; done");
        Thread.sleep(300);

        File so = File.createTempFile("harmonydeck-scrcpy-", ".so");
        try (InputStream in = HosStream.class.getResourceAsStream(SO_RESOURCE)) {
            if (in == null) throw new IllegalStateException("missing " + SO_RESOURCE);
            Files.copy(in, so.toPath(), StandardCopyOption.REPLACE_EXISTING);
        }
        // Reuse the files already on the phone. The user only permits touch
        // debugging, not writing files to the device.
        so.delete();

        Agent agent = startAgent(hdc, sn, agentPort);

        hdc(hdc, "-t", sn, "shell",
                "uitest start-daemon singleness --extension-name libscreen_casting.z.so " +
                "-scale " + scale + " -frameRate " + frameRate +
                " -bitRate " + bitRate + " -p 5000 " +
                "-iFrameInterval 500 -repeatInterval 8 &");
        Thread.sleep(1800);

        hdc(hdc, "-t", sn, "fport", "tcp:" + port, "localabstract:scrcpy_grpc_socket");
        Thread.sleep(200);

        ManagedChannel channel = NettyChannelBuilder
                .forAddress("127.0.0.1", port)
                .usePlaintext()
                .maxInboundMessageSize(64 * 1024 * 1024)
                .build();

        DataOutputStream out = new DataOutputStream(new BufferedOutputStream(rawOut, 1 << 20));
        out.write(MAGIC.getBytes(StandardCharsets.US_ASCII));
        out.flush();

        Runtime.getRuntime().addShutdownHook(new Thread(() -> {
            try {
                channel.shutdownNow();
            } catch (Throwable ignored) {
            }
            try {
                if (agent != null) agent.socket.close();
            } catch (Throwable ignored) {
            }
            try {
                hdc(hdc, "-t", sn, "shell",
                        "for p in $(pidof uitest 2>/dev/null); do kill -9 $p; done");
            } catch (Throwable ignored) {
            }
        }));

        if (agent != null) {
            Thread input = new Thread(() -> inputLoop(agent));
            input.setDaemon(true);
            input.start();
        }

        ScrcpyServiceGrpc.c stub = ScrcpyServiceGrpc.a(channel);
        Scrcpy.Empty empty = Scrcpy.Empty.getDefaultInstance();
        Thread idr = new Thread(() -> {
            try {
                Thread.sleep(900);
                stub.b(empty);
                System.err.println("IDR requested");
            } catch (Throwable t) {
                t.printStackTrace();
            }
        });
        idr.setDaemon(true);
        idr.start();

        ScheduledExecutorService heartbeat = Executors.newSingleThreadScheduledExecutor(r -> {
            Thread t = new Thread(r);
            t.setDaemon(true);
            return t;
        });
        heartbeat.scheduleAtFixedRate(() -> {
            try {
                stub.b(empty);
            } catch (Throwable ignored) {
            }
        }, 1, 1, TimeUnit.SECONDS);

        Iterator<Scrcpy.ReplyMessage> messages = stub.a(empty);
        int frames = 0;
        long lastLog = System.currentTimeMillis();
        while (messages.hasNext()) {
            Scrcpy.ReplyMessage message = messages.next();
            Scrcpy.ParamValue value = message.getPayloadMap().get("data");
            if (value == null) continue;
            byte[] bytes = value.getValBytes().toByteArray();
            if (bytes.length == 0) continue;
            out.writeInt(bytes.length);
            out.write(bytes);
            out.flush();
            frames++;
            long now = System.currentTimeMillis();
            if (now - lastLog >= 2000) {
                System.err.println("FRAMES " + frames);
                lastLog = now;
            }
        }
        System.err.println("EOF frames=" + frames);
        channel.shutdownNow();
    }

    private static Agent startAgent(String hdc, String sn, int agentPort) {
        try {
            File agentSo = File.createTempFile("harmonydeck-agent-", ".so");
            try (InputStream in = HosStream.class.getResourceAsStream(AGENT_RESOURCE)) {
                if (in == null) throw new IllegalStateException("missing " + AGENT_RESOURCE);
                Files.copy(in, agentSo.toPath(), StandardCopyOption.REPLACE_EXISTING);
            }
            // Do not push agent.so: it is already present from the prior run.
            agentSo.delete();

            hdc(hdc, "-t", sn, "shell", "uitest start-daemon singleness &");
            Thread.sleep(1400);
            hdc(hdc, "-t", sn, "fport", "tcp:" + agentPort, "localabstract:uitest_socket");
            Thread.sleep(200);

            for (int i = 0; i < 15; i++) {
                try {
                    Socket socket = new Socket("127.0.0.1", agentPort);
                    System.err.println("AGENT_READY " + agentPort);
                    return new Agent(socket);
                } catch (Throwable t) {
                    Thread.sleep(200);
                }
            }
            System.err.println("AGENT_FAILED");
        } catch (Throwable t) {
            System.err.println("AGENT_FAILED " + t);
        }
        return null;
    }

    private static void inputLoop(Agent agent) {
        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(System.in, StandardCharsets.UTF_8))) {
            String line;
            while ((line = reader.readLine()) != null) {
                line = line.trim();
                if (line.isEmpty()) continue;
                String[] parts = line.split("\\s+");
                if (parts.length < 3) continue;
                String api = switch (parts[0]) {
                    case "D" -> "touchDown";
                    case "M" -> "touchMove";
                    case "U" -> "touchUp";
                    default -> null;
                };
                if (api == null) continue;
                int x;
                int y;
                try {
                    x = Integer.parseInt(parts[1]);
                    y = Integer.parseInt(parts[2]);
                } catch (NumberFormatException e) {
                    continue;
                }
                sendTouch(agent, api, x, y);
            }
        } catch (Throwable t) {
            System.err.println("INPUT_EOF " + t);
        }
    }

    private static void sendTouch(Agent agent, String api, int x, int y) {
        String json = "{\"module\":\"" + AGENT_MODULE + "\",\"method\":\"Gestures\"," +
                "\"params\":{\"api\":\"" + api + "\",\"args\":{\"x\":" + x + ",\"y\":" + y + "}}}";
        try {
            long started = System.nanoTime();
            agent.out.write(json.getBytes(StandardCharsets.UTF_8));
            agent.out.flush();
            readLine(agent.in);
            long ms = (System.nanoTime() - started) / 1_000_000L;
            System.err.println("TOUCH " + api + " " + ms + "ms");
        } catch (Throwable t) {
            System.err.println("TOUCH_FAILED " + api + " " + t);
        }
    }

    private static String readLine(InputStream in) throws Exception {
        StringBuilder builder = new StringBuilder();
        int value;
        while ((value = in.read()) != -1) {
            if (value == '\n') break;
            if (value != '\r') builder.append((char) value);
            if (builder.length() > 4096) break;
        }
        return builder.toString();
    }

    private static void hdc(String hdc, String... args) throws Exception {
        String[] command = new String[args.length + 1];
        command[0] = hdc;
        System.arraycopy(args, 0, command, 1, args.length);
        Process process = new ProcessBuilder(command).redirectErrorStream(true).start();
        byte[] ignored = process.getInputStream().readAllBytes();
        int code = process.waitFor();
        if (code != 0) {
            System.err.println("hdc failed(" + code + "): " + new String(ignored));
        }
    }
}
