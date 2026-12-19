"""Generate Ridgeline's resource XML and launcher icon. Run: python3 -I gen_resources.py <project_dir>"""
import sys, os
from xml.sax.saxutils import escape
from PIL import Image, ImageDraw

root = sys.argv[1]
res = os.path.join(root, "resources")

# Must match Fields.NAMES / Fields.ALL / Fields.CHARTABLE and Cfg in source/.
NAMES = ["Off", "Steps", "Calories", "Intensity min", "Floors", "Distance",
         "Heart rate", "Body Battery", "Stress", "Battery %", "Battery days",
         "Notifications", "Weather", "Sunrise/sunset", "Altitude", "Solar"]
ALL = [0, 6, 7, 1, 3, 2, 8, 4, 5, 9, 10, 12, 13, 14, 11, 15]
CHARTABLE = [0, 6, 7, 8, 1, 14]
SLOTS = [  # key, title, default, chart?
    ("gaugeL", "Top left", 3, False),
    ("gaugeR", "Top right", 1, False),
    ("infoL", "Upper left", 13, False),
    ("infoR", "Upper right", 12, False),
    ("ring", "Ring", 10, False),
    ("label", "Center", 7, False),
    ("chartL", "Graph left", 6, True),
    ("chartR", "Graph right", 1, True),
    ("bottom", "Bottom", 6, False),
]
ACCENTS = ["White", "Red", "Orange", "Yellow", "Green", "Blue", "Purple"]

strings = ['<strings>', '    <string id="AppName">Ridgeline</string>',
           '    <string id="Accent">Accent colour</string>',
           '    <string id="Seconds">Show seconds</string>']
for i, n in enumerate(NAMES):
    strings.append(f'    <string id="F{i}">{escape(n)}</string>')
for key, title, _, _ in SLOTS:
    strings.append(f'    <string id="S_{key}">{escape(title)}</string>')
for i, n in enumerate(ACCENTS):
    strings.append(f'    <string id="A{i}">{n}</string>')
strings.append('</strings>')

props = ['<properties>']
for key, _, default, _ in SLOTS:
    props.append(f'    <property id="{key}" type="number">{default}</property>')
props += ['    <property id="accent" type="number">0</property>',
          '    <property id="seconds" type="boolean">true</property>',
          '</properties>']

settings = ['<settings>']
for key, _, _, chart in SLOTS:
    settings.append(f'    <setting propertyKey="@Properties.{key}" title="@Strings.S_{key}">')
    settings.append('        <settingConfig type="list">')
    for v in (CHARTABLE if chart else ALL):
        settings.append(f'            <listEntry value="{v}">@Strings.F{v}</listEntry>')
    settings.append('        </settingConfig>')
    settings.append('    </setting>')
settings.append('    <setting propertyKey="@Properties.accent" title="@Strings.Accent">')
settings.append('        <settingConfig type="list">')
for i in range(len(ACCENTS)):
    settings.append(f'            <listEntry value="{i}">@Strings.A{i}</listEntry>')
settings.append('        </settingConfig>')
settings.append('    </setting>')
settings.append('    <setting propertyKey="@Properties.seconds" title="@Strings.Seconds">')
settings.append('        <settingConfig type="boolean" />')
settings.append('    </setting>')
settings.append('</settings>')

drawables = ['<drawables>', '    <bitmap id="LauncherIcon" filename="launcher_icon.png" />', '</drawables>']

def write(rel, lines):
    path = os.path.join(res, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")

write("strings/strings.xml", strings)
write("settings/properties.xml", props)
write("settings/settings.xml", settings)
write("drawables/drawables.xml", drawables)

# Launcher icon: two top gauges over a ring, white on black. The compiler
# rescales it to the device's launcher size.
S = 70
img = Image.new("RGB", (S, S), (0, 0, 0))
d = ImageDraw.Draw(img)
d.arc([5, 5, S - 6, S - 6], 140, 178, fill=(255, 255, 255), width=5)
d.arc([5, 5, S - 6, S - 6], 182, 220, fill=(85, 85, 85), width=5)
d.arc([5, 5, S - 6, S - 6], 322, 400, fill=(255, 255, 255), width=5)
d.rectangle([18, 30, 26, 46], fill=(255, 255, 255))
d.rectangle([30, 30, 38, 46], fill=(255, 255, 255))
d.ellipse([42, 30, 58, 46], outline=(255, 255, 255), width=3)
img.save(os.path.join(res, "drawables", "launcher_icon.png"))
print("resources written")
