import odb
import openroadpy

ODB_FILE = (
    "build/results/sky130hd/systolic_array/"
    "sys_array_top/1_synth.odb"
)

# Create OpenDB database
db = odb.dbDatabase.create()

# Load synthesized database
odb.read_db(db, ODB_FILE)

# Access design block
chip = db.getChip()
block = chip.getBlock()

# Print design information
print("\n========== DESIGN INFO ==========")

print("Design:", block.getName())
print("Instances:", len(block.getInsts()))
print("Nets:", len(block.getNets()))
print("BTerms:", len(block.getBTerms()))
print("Rows:", len(block.getRows()))
print("Blockages:", len(block.getBlockages()))

print("=================================")
