import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.File;

public class InspectBright {
    public static void main(String[] args) throws Exception {
        BufferedImage src = ImageIO.read(new File(args[0]));
        int W = 80, H = 80;
        BufferedImage img = new BufferedImage(W, H, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        g.drawImage(src, 0, 0, W, H, null);
        g.dispose();
        String ramp = " .:-=+*#%@";
        for (int y = 0; y < H; y++) {
            StringBuilder sb = new StringBuilder();
            for (int x = 0; x < W; x++) {
                Color c = new Color(img.getRGB(x, y));
                int lum = (int)(0.299*c.getRed() + 0.587*c.getGreen() + 0.114*c.getBlue());
                sb.append(ramp.charAt(Math.min(9, lum * 10 / 256)));
            }
            System.out.println(sb.toString());
        }
        System.out.println("=== saturation map (S>60) ===");
        for (int y = 0; y < H; y++) {
            StringBuilder sb = new StringBuilder();
            for (int x = 0; x < W; x++) {
                Color c = new Color(img.getRGB(x, y));
                int max = Math.max(c.getRed(), Math.max(c.getGreen(), c.getBlue()));
                int min = Math.min(c.getRed(), Math.min(c.getGreen(), c.getBlue()));
                int s = max == 0 ? 0 : (max - min) * 100 / max;
                sb.append(s > 70 ? '#' : s > 40 ? '+' : s > 20 ? '-' : '.');
            }
            System.out.println(sb.toString());
        }
    }
}
