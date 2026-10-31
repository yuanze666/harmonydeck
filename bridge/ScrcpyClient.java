import com.huawei.hosscrcpy.protocol.Scrcpy;
import com.huawei.hosscrcpy.protocol.ScrcpyServiceGrpc;

import io.grpc.ManagedChannel;
import io.grpc.netty.shaded.io.grpc.netty.NettyChannelBuilder;

import java.io.BufferedOutputStream;
import java.io.DataOutputStream;
import java.io.FileDescriptor;
import java.io.FileOutputStream;
import java.io.PrintStream;
import java.util.Iterator;

public final class ScrcpyClient {
    public static void main(String[] args) throws Exception {
        int port = args.length > 0 ? Integer.parseInt(args[0]) : 5000;
        ManagedChannel channel = NettyChannelBuilder
                .forAddress("127.0.0.1", port)
                .usePlaintext()
                .maxInboundMessageSize(64 * 1024 * 1024)
                .build();
        FileOutputStream rawOut = new FileOutputStream(FileDescriptor.out);
        System.setOut(new PrintStream(System.err, true));
        DataOutputStream out = new DataOutputStream(new BufferedOutputStream(rawOut, 1 << 20));
        try {
            Iterator<Scrcpy.ReplyMessage> messages =
                    ScrcpyServiceGrpc.a(channel).a(Scrcpy.Empty.getDefaultInstance());
            int frames = 0;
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
                if (frames % 60 == 0) System.err.println("FRAMES " + frames);
            }
            System.err.println("EOF frames=" + frames);
        } finally {
            channel.shutdownNow();
        }
    }
}
