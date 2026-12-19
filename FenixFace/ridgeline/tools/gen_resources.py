"""Generate Ridgeline's resource XML and launcher icon. Run: python3 -I gen_resources.py <project_dir>"""
import sys, os
from xml.sax.saxutils import escape
from PIL import Image, ImageDraw

root = sys.argv[1]
res = os.path.join(root, "resources")

# Must match Fields.ALL / Fields.NAMES / Fields.CHARTABLE and Cfg in source/.
# Ids are the shared Metric's (shared/source/Metric.mc); 100 and 101 are
# Ridgeline's own (battery in days, solar).
FIELDS = [  # id, name, in picker order
    (0, "Off"), (1, "Heart rate"), (9, "Body Battery"), (10, "Stress"), (5, "Steps"),
    (7, "Floors"), (8, "Intensity min"), (2, "Active calories"), (3, "Total calories"),
    (6, "Distance"), (4, "Notifications"), (11, "Battery %"), (100, "Battery days"),
    (17, "Weather"), (12, "Sunrise/sunset"), (13, "UV index"), (16, "Altitude"),
    (14, "Run this week"), (15, "Bike this week"), (18, "Next event"),
    (19, "Training status"), (20, "Recovery time"), (101, "Solar"),
]
ALL = [i for i, _ in FIELDS]
CHARTABLE = [0, 9, 10, 1, 5, 16]
SLOTS = [  # key, title, default (Metric id), chart?
    ("gaugeL", "Top left", 5, False),      # steps
    ("gaugeR", "Top right", 7, False),     # floors
    ("infoL", "Upper left", 12, False),    # sunrise/sunset
    ("infoR", "Upper right", 17, False),   # weather
    ("ring", "Ring", 100, False),          # battery days
    ("label", "Center", 4, False),         # notifications
    ("chartL", "Graph left", 9, True),     # Body Battery
    ("chartR", "Graph right", 10, True),   # stress
    ("bottom", "Bottom", 1, False),        # heart rate
]
# The shared accent palette (Palette.ACCENTS); Glacier (1) is the default. It
# marks the newest bar of a heart-rate, steps or altitude graph.
ACCENTS = ["Sage", "Glacier", "Ember", "Lime", "Coral", "Gold", "Violet", "White"]

strings = ['<strings>', '    <string id="AppName">Ridgeline</string>',
           '    <string id="Accent">Accent colour</string>']
for i, n in FIELDS:
    strings.append(f'    <string id="F{i}">{escape(n)}</string>')
for key, title, _, _ in SLOTS:
    strings.append(f'    <string id="S_{key}">{escape(title)}</string>')
for i, n in enumerate(ACCENTS):
    strings.append(f'    <string id="A{i}">{n}</string>')
strings.append('</strings>')

props = ['<properties>']
for key, _, default, _ in SLOTS:
    props.append(f'    <property id="{key}" type="number">{default}</property>')
props += ['    <property id="accent" type="number">1</property>',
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
