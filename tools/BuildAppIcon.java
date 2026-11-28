import javax.imageio.ImageIO;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.io.File;

/**
 * 用用户提供的原图生成 Android / iOS 应用图标。
 * 只按各平台需要的尺寸等比压缩原图，不裁剪、不加背景。
 * 用法：java BuildAppIcon.java <source.jpg> <projectRoot>
 */
public class BuildAppIcon {
    public static void main(String[] args) throws Exception {
        File srcFile = new File(args[0]);
        File root = new File(args[1]);
        BufferedImage src = ImageIO.read(srcFile);
        if (src == null) {
            throw new IllegalArgumentException("无法读取图片: " + srcFile);
        }

        // Android legacy launcher icons：整张原图直接缩放到各密度尺寸
        int[] densities = {48, 72, 96, 144, 192};
        String[] dirs = {"mipmap-mdpi", "mipmap-hdpi", "mipmap-xhdpi", "mipmap-xxhdpi", "mipmap-xxxhdpi"};
        File resDir = new File(root, "android/app/src/main/res");
        for (int i = 0; i < densities.length; i++) {
            writePng(resize(src, densities[i]), new File(new File(resDir, dirs[i]), "ic_launcher.png"));
        }

        // 不再使用自适应图标分层配置，避免系统 mask 再次裁掉原图边缘。
        File anyDpi = new File(resDir, "mipmap-anydpi-v26");
        deleteIfExists(new File(anyDpi, "ic_launcher.xml"));
        deleteIfExists(new File(anyDpi, "ic_launcher_foreground.png"));
        deleteIfExists(new File(anyDpi, "ic_launcher_background.png"));

        // iOS 1024 marketing icon + asset catalog 尺寸，全部直接缩放原图
        File iosDir = new File(root, "ios/Runner/Assets.xcassets/AppIcon.appiconset");
        int M = 1024;
        BufferedImage ios = resize(src, M);
        writePng(ios, new File(iosDir, "Icon-App-1024x1024@1x.png"));

        String[] names = {
            "Icon-App-20x20@1x.png", "Icon-App-20x20@2x.png", "Icon-App-20x20@3x.png",
            "Icon-App-29x29@1x.png", "Icon-App-29x29@2x.png", "Icon-App-29x29@3x.png",
            "Icon-App-40x40@1x.png", "Icon-App-40x40@2x.png", "Icon-App-40x40@3x.png",
            "Icon-App-60x60@2x.png", "Icon-App-60x60@3x.png",
            "Icon-App-76x76@1x.png", "Icon-App-76x76@2x.png", "Icon-App-83.5x83.5@2x.png"
        };
        int[] sizes = {20, 40, 60, 29, 58, 87, 40, 80, 120, 120, 180, 76, 152, 167};
        for (int i = 0; i < names.length; i++) {
            writePng(resize(src, sizes[i]), new File(iosDir, names[i]));
        }

        // 供用户预览
        File preview = new File(root, "docs/icon-preview.png");
        preview.getParentFile().mkdirs();
        writePng(ios, preview);
        System.out.println("icons written from full source: " + src.getWidth() + "x" + src.getHeight());
    }

    static BufferedImage resize(BufferedImage src, int size) {
        BufferedImage out = new BufferedImage(size, size, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = out.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BICUBIC);
        g.drawImage(src, 0, 0, size, size, null);
        g.dispose();
        return out;
    }

    static void writePng(BufferedImage img, File out) throws Exception {
        out.getParentFile().mkdirs();
        ImageIO.write(img, "png", out);
    }

    static void deleteIfExists(File file) {
        if (file.exists() && !file.delete()) {
            file.deleteOnExit();
        }
    }
}
