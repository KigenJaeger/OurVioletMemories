import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.File;

public class InspectImage {
    public static void main(String[] args) throws Exception {
        BufferedImage src = ImageIO.read(new File(args[0]));
        System.out.println("size=" + src.getWidth() + "x" + src.getHeight());
        int W = 64, H = 64;
        BufferedImage img = new BufferedImage(W, H, BufferedImage.TYPE_INT_ARGB);
        Graphics2D g = img.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        g.drawImage(src, 0, 0, W, H, null);
        g.dispose();
        for (int y = 0; y < H; y++) {
            StringBuilder sb = new StringBuilder();
            for (int x = 0; x < W; x++) {
                Color c = new Color(img.getRGB(x, y), true);
                int r = c.getRed(), gg = c.getGreen(), b = c.getBlue(), a = c.getAlpha();
                if (a < 64) { sb.append(' '); continue; }
                int max = Math.max(r, Math.max(gg, b)), min = Math.min(r, Math.min(gg, b));
                int v = max, s = max == 0 ? 0 : (max - min) * 100 / max;
                char ch;
                if (v < 45) ch = '@';
                else if (v < 85) ch = '#';
                else if (v < 130) ch = 'O';
                else if (v < 175) ch = 'o';
                else if (v < 215) ch = '-';
                else ch = '.';
                if (s > 25) {
                    if (r >= gg && r >= b) ch = (gg > b * 1.25f) ? 'Y' : (b > gg * 1.25f) ? 'M' : 'R';
                    else if (gg >= r && gg >= b) ch = (b > r * 1.25f) ? 'C' : (r > b * 1.25f) ? 'Y' : 'G';
                    else ch = (r > gg * 1.25f) ? 'M' : 'B';
                }
                sb.append(ch);
            }
            System.out.println(sb.toString());
        }
        // 8x8 网格主色（十六进制）
        System.out.println("=== 8x8 avg colors ===");
        for (int gy = 0; gy < 8; gy++) {
            StringBuilder sb = new StringBuilder();
            for (int gx = 0; gx < 8; gx++) {
                int sr = 0, sg = 0, sb2 = 0, n = 0;
                for (int y = gy * 8; y < gy * 8 + 8; y++) for (int x = gx * 8; x < gx * 8 + 8; x++) {
                    Color c = new Color(img.getRGB(x, y), true);
                    sr += c.getRed(); sg += c.getGreen(); sb2 += c.getBlue(); n++;
                }
                sb.append(String.format("#%02X%02X%02X ", sr / n, sg / n, sb2 / n));
            }
            System.out.println(sb.toString());
        }
    }
}
