
from pathlib import Path
import re

src = Path("partition_out/sys_top_partitioned.v")
out = Path("partition_out/blocks")
out.mkdir(parents=True, exist_ok=True)

text = src.read_text()

# Preserve any file-level directives before the first module.
matches = list(re.finditer(
    r"(?m)^module\s+([A-Za-z_]\w*)\b",
    text
))

prefix = text[:matches[0].start()] if matches else ""

for i, match in enumerate(matches):
    name = match.group(1)

    end = re.search(r"(?m)^endmodule\b", text[match.start():])
    if not end:
        raise RuntimeError(f"Missing endmodule for {name}")

    end_pos = match.start() + end.end()
    module_text = text[match.start():end_pos]

    if name.startswith("sys_top_part"):
        path = out / f"{name}.v"
        path.write_text(prefix + module_text + "\n")
        print(f"Extracted {path}")

    elif name == "sys_top":
        path = out / "sys_top_wrapper.v"
        path.write_text(prefix + module_text + "\n")
        print(f"Extracted {path}")
