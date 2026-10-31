import com.huawei.hosscrcpy.api.HosRemoteConfig;
import com.huawei.hosscrcpy.api.HosRemoteDevice;
import com.huawei.hosscrcpy.api.ScreenCapCallback;

import java.io.BufferedOutputStream;
import java.io.DataOutputStream;
import java.nio.ByteBuffer;

/**
 * Minimal bridge around DevEco Studio's HOScrcpy component.
 * Writes length-prefixed H.264 access units to stdout; logs go to stderr.
 * This class is for local use with the Huawei component already installed
 * by DevEco Studio; it does not redistribute that component.
 */
public final class HosBridge {
    private static final Object WRITE_LOCK = new Object();
    private static volatile boolean running = true;

    public static void main(String[] args) throws Exception {
        if (args.length < 2) {
            System.err.println("usage: HosBridge <hdc-path> <serial> [fps] [bitrate-mbps]");
            System.exit(2);
        }
        String hdc = args[0];
        String sn = args[1];
        int fps = args.length > 2 ? Integer.parseInt(args[2]) : 60;
        int bitrate = args.length > 3 ? Integer.parseInt(args[3]) : 20;

        HosRemoteConfig config = new HosRemoteConfig(sn);
        config.setHdcPath(hdc);
        config.setFrameRate(fps);
        config.setBitRate(bitrate);
        config.setScale(1);
        config.setImageScaleSize(1.0f);
        config.setIFrameInterval(1000);

        DataOutputStream out = new DataOutputStream(new BufferedOutputStream(System.out, 1 << 20));
        HosRemoteDevice device = new HosRemoteDevice(config);
        final int[] frames = {0};
        final long[] lastLog = {System.currentTimeMillis()};

        device.startCaptureScreen(new ScreenCapCallback() {
            @Override
            public void onReady() {
                System.err.println("READY");
            }

            @Override
            public void onData(ByteBuffer buffer) {
                try {
                    ByteBuffer copy = buffer.duplicate();
                    int length = copy.remaining();
                    if (length <= 0) return;
                    byte[] data = new byte[length];
                    copy.get(data);
                    synchronized (WRITE_LOCK) {
                        out.writeInt(length);
                        out.write(data);
                        out.flush();
                    }
                    frames[0]++;
                    long now = System.currentTimeMillis();
                    if (now - lastLog[0] >= 2000) {
                        System.err.println("FRAMES " + frames[0]);
                        lastLog[0] = now;
                    }
                } catch (Throwable t) {
                    t.printStackTrace();
                }
            }

            @Override
            public void onException(Throwable throwable) {
                throwable.printStackTrace();
                running = false;
            }
        });

        Runtime.getRuntime().addShutdownHook(new Thread(() -> {
            running = false;
            try { device.stopCaptureScreen(); } catch (Throwable ignored) {}
        }));

        while (running) {
            Thread.sleep(200);
        }
        device.stopCaptureScreen();
    }
}
