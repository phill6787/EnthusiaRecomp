// Ghidra post-script: decompile loader-stall targets + find field8 writers.
// Run via: analyzeHeadless <projDir> Enthusia -process SLUS_209.67 -postScript DecompileTargets.java <outFile>
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.*;
import ghidra.program.model.address.*;
import ghidra.program.model.listing.*;
import ghidra.program.model.symbol.*;
import java.io.*;
import java.util.*;

public class DecompileTargets extends GhidraScript {

    private static final String[] TARGETS = {
        "0x002BA0B0", // StartRead
        "0x002BBD28", // loader state machine dispatcher
        "0x002BA2A0", // (field8 != 1) check
        "0x002BA248", // DelayThread loop
        "0x002BC6A8", // producer
        "0x002BC7D8", // vtable+0x18
        "0x002BC900", // vtable+0x40
        "0x002B9F98", // manager init / StartThread
        "0x004CA7D8", // field8 itself (data)
    };

    private PrintWriter out;

    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        String outPath = args.length > 0 ? args[0] : "ghidra_decompile.txt";
        out = new PrintWriter(new FileWriter(outPath));

        AddressFactory af = currentProgram.getAddressFactory();
        out.println("=== IMAGE BASE: " + currentProgram.getImageBase() + " ===");
        out.println("=== PROGRAM: " + currentProgram.getName() + " ===");
        out.flush();

        DecompInterface ifc = new DecompInterface();
        ifc.openProgram(currentProgram);

        // 1. Decompile named targets
        for (String t : TARGETS) {
            Address addr = af.getAddress(t);
            Function f = getFunctionAt(addr);
            if (f == null) f = getFunctionContaining(addr);
            out.println("\n\n########## TARGET " + t + " -> " +
                (f != null ? f.getName() + " @ " + f.getEntryPoint() : "NO FUNCTION") + " ##########");
            if (f != null) decompile(ifc, f);
            out.flush();
        }

        // 2. All references to field8 (0x4CA7D8) — who reads/writes it
        Address field8 = af.getAddress("0x004CA7D8");
        out.println("\n\n########## REFERENCES TO field8 0x4CA7D8 ##########");
        ReferenceManager rm = currentProgram.getReferenceManager();
        for (Reference ref : rm.getReferencesTo(field8)) {
            Address from = ref.getFromAddress();
            Function f = getFunctionContaining(from);
            out.println("ref from " + from + " type=" + ref.getReferenceType() +
                " in " + (f != null ? f.getName() + "@" + f.getEntryPoint() : "??"));
            if (f != null) decompile(ifc, f);
            out.flush();
        }

        // 3. References to the whole mgr object base 0x4CA7D0 (offset +8 writes may go via base reg)
        Address mgr = af.getAddress("0x004CA7D0");
        out.println("\n\n########## REFERENCES TO mgr base 0x4CA7D0 ##########");
        for (Reference ref : rm.getReferencesTo(mgr)) {
            Address from = ref.getFromAddress();
            Function f = getFunctionContaining(from);
            out.println("ref from " + from + " type=" + ref.getReferenceType() +
                " in " + (f != null ? f.getName() + "@" + f.getEntryPoint() : "??"));
            if (f != null) decompile(ifc, f);
            out.flush();
        }

        // 4. sceCdCallback symbol + xrefs
        out.println("\n\n########## sceCdCallback SYMBOLS/XREFS ##########");
        SymbolTable st = currentProgram.getSymbolTable();
        for (Symbol s : st.getSymbols("sceCdCallback")) {
            out.println("symbol " + s.getName() + " @ " + s.getAddress());
            for (Reference ref : rm.getReferencesTo(s.getAddress())) {
                Address from = ref.getFromAddress();
                Function f = getFunctionContaining(from);
                out.println("  xref from " + from + " in " +
                    (f != null ? f.getName() + "@" + f.getEntryPoint() : "??"));
                if (f != null) decompile(ifc, f);
            }
        }
        // also search all symbols containing CdCallback / CdSync / CdRead
        out.println("\n-- symbols matching *Cd* --");
        SymbolIterator si = st.getAllSymbols(true);
        while (si.hasNext()) {
            Symbol s = si.next();
            String n = s.getName();
            if (n.contains("Cd") || n.contains("cd")) {
                out.println("  " + n + " @ " + s.getAddress());
            }
        }

        // 5. Callers of StartRead 0x2BA0B0 (depth-1)
        Address startRead = af.getAddress("0x002BA0B0");
        Function sf = getFunctionAt(startRead);
        if (sf == null) sf = getFunctionContaining(startRead);
        if (sf != null) {
            out.println("\n\n########## CALLERS OF " + sf.getName() + " ##########");
            for (Reference ref : rm.getReferencesTo(sf.getEntryPoint())) {
                if (ref.getReferenceType().isCall()) {
                    Function caller = getFunctionContaining(ref.getFromAddress());
                    out.println("caller " + ref.getFromAddress() + " in " +
                        (caller != null ? caller.getName() + "@" + caller.getEntryPoint() : "??"));
                    if (caller != null) decompile(ifc, caller);
                    out.flush();
                }
            }
        }

        out.println("\n=== DONE ===");
        out.close();
        println("Wrote " + outPath);
    }

    private void decompile(DecompInterface ifc, Function f) {
        DecompileResults res = ifc.decompileFunction(f, 120, monitor);
        if (res.decompileCompleted()) {
            out.println(res.getDecompiledFunction().getC());
        } else {
            out.println("// decompile failed: " + res.getErrorMessage());
        }
        out.println("// ---- end " + f.getName() + " ----");
    }
}
