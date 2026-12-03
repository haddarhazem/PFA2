"""Build the LinkedIn carousel: 7 pages at 4:5 (2160x2700), saved as one PDF."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).parent
SHOTS = HERE.parent / "screenshots"
W, H = 2160, 2700
BG = (243, 244, 246)
INK = (15, 23, 42)
MUTED = (100, 116, 139)
FONT_B = "C:/Windows/Fonts/segoeuib.ttf"
FONT_R = "C:/Windows/Fonts/segoeui.ttf"


def shadowed(canvas, img, box_xy, radius=0):
    x, y = box_xy
    sh = Image.new("RGBA", (img.width + 120, img.height + 120), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((60, 70, img.width + 60, img.height + 70), radius + 6, fill=(15, 23, 42, 70))
    sh = sh.filter(ImageFilter.GaussianBlur(28))
    canvas.alpha_composite(sh, (x - 60, y - 60))
    if radius:
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width, img.height), radius, fill=255)
        canvas.paste(img, (x, y), mask)
    else:
        canvas.paste(img, (x, y))


def report_page(path):
    """A report page, centred on the canvas like a sheet of paper."""
    c = Image.new("RGBA", (W, H), BG + (255,))
    page = Image.open(path).convert("RGB")
    ph = H - 240
    pw = round(page.width * ph / page.height)
    page = page.resize((pw, ph), Image.LANCZOS)
    shadowed(c, page, ((W - pw) // 2, 120))
    return c.convert("RGB")


def full_image(path):
    """An image that is already 4:5 (the architecture diagram)."""
    return Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS)


def screenshot_page(path, title, subtitle, crop=(0, 0, 1, 1)):
    """A screenshot under a short title, sized for a phone screen."""
    c = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(c)
    tf = ImageFont.truetype(FONT_B, 104)
    sf = ImageFont.truetype(FONT_R, 60)
    shot = Image.open(path).convert("RGB")
    l, t, r, b = crop
    shot = shot.crop((round(l * shot.width), round(t * shot.height), round(r * shot.width), round(b * shot.height)))
    sw = W - 160
    sh = round(shot.height * sw / shot.width)
    max_h = H - 700
    if sh > max_h:
        sh = max_h
        sw = round(shot.width * sh / shot.height)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    head = 300  # title + subtitle + gap
    top = (H - head - sh) // 2
    d.text((W // 2, top + 60), title, font=tf, fill=INK, anchor="mm")
    d.text((W // 2, top + 180), subtitle, font=sf, fill=MUTED, anchor="mm")
    shadowed(c, shot, ((W - sw) // 2, top + head), radius=28)
    return c.convert("RGB")


pages = [
    report_page(HERE / "report-01.png"),
    report_page(HERE / "report-02.png"),
    report_page(HERE / "toc.png"),
    full_image(HERE.parent / "diagrams" / "pfa2-architecture.png"),
    screenshot_page(SHOTS / "07-argocd-applications.png",
                    "GitOps with Argo CD", "Every application Healthy and Synced from git", crop=(0.145, 0, 1, 0.93)),
    screenshot_page(SHOTS / "06-cluster-terminal.png",
                    "Kubernetes on AWS", "Staging and production running side by side"),
    screenshot_page(SHOTS / "09-grafana-dashboard.png",
                    "Monitoring in production", "Prometheus metrics and Grafana dashboards", crop=(0, 0.06, 1, 0.79)),
]
out = HERE / "pfa2-linkedin-carousel.pdf"
pages[0].save(out, save_all=True, append_images=pages[1:], resolution=200, quality=90)
for i, p in enumerate(pages, 1):
    p.resize((W // 4, H // 4), Image.LANCZOS).save(HERE / f"preview-{i}.png")
print(out, f"{out.stat().st_size / 1e6:.1f} MB")
