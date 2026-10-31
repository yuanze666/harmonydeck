import com.huawei.hosscrcpy.protocol.ScrcpyServiceGrpc;
public class InspectService {
  public static void main(String[] args) {
    ScrcpyServiceGrpc.d().getMethods().forEach(m -> System.out.println(m.getFullMethodName()+" type="+m.getType()));
  }
}
