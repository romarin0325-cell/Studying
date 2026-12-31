import java.io.File;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.List;
import com.android.apksig.ApkSigner;
import com.android.apksig.ApkVerifier;

/** 시험용 서명. java -cp apksig.jar Sign.java 키저장소 원본.apk 결과.apk (암호는 환경 변수 KEY_PASS) */
public final class Sign {
    public static void main(String[] a) throws Exception {
        char[] pass = System.getenv("KEY_PASS").toCharArray();
        KeyStore store = KeyStore.getInstance(new File(a[0]), pass);
        var key = (PrivateKey) store.getKey("garden", pass);
        var cert = (X509Certificate) store.getCertificate("garden");
        var signer = new ApkSigner.SignerConfig.Builder("garden", key, List.of(cert)).build();
        new ApkSigner.Builder(List.of(signer)).setInputApk(new File(a[1])).setOutputApk(new File(a[2]))
            .setV1SigningEnabled(true).setV2SigningEnabled(true).setV3SigningEnabled(true).setV4SigningEnabled(false)
            .setLibraryPageAlignmentBytes(16384).setAlignmentPreserved(true).setDebuggableApkPermitted(false).build().sign();
        var c = new ApkVerifier.Builder(new File(a[2])).build().verify();
        System.out.printf("signed=%s v2=%s v3=%s warnings=%d%n", c.isVerified(), c.isVerifiedUsingV2Scheme(), c.isVerifiedUsingV3Scheme(), c.getWarnings().size());
        c.getAllErrors().forEach(System.err::println);
        if (!c.isVerified() || !c.isVerifiedUsingV2Scheme()) System.exit(1);
    }
}
