import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.*;
import ghidra.program.model.listing.*;
import java.io.*;

public class ExportAllFunctions extends GhidraScript {
    @Override
    public void run() throws Exception {
        String outDir = "G:/test/EnthusiaRecomp/logs/decomp_all";
        new File(outDir).mkdirs();
        DecompInterface ifc = new DecompInterface();
        ifc.openProgram(currentProgram);
        FunctionIterator it = currentProgram.getFunctionManager().getFunctions(true);
        int n = 0;
        while (it.hasNext() && !monitor.isCancelled()) {
            Function f = it.next();
            String name = f.getName();
            long ep = f.getEntryPoint().getOffset();
            String fname = String.format("%08x_%s.c", ep, name.replaceAll("[^A-Za-z0-9_.-]","_"));
            File out = new File(outDir, fname);
            if (out.exists()) continue;
            DecompileResults res = ifc.decompileFunction(f, 60, monitor);
            String code;
            if (res != null && res.decompileCompleted()) {
                code = res.getDecompiledFunction().getC();
            } else {
                code = "/* decompile failed */\n";
            }
            try (PrintWriter w = new PrintWriter(new OutputStreamWriter(new FileOutputStream(out), "UTF-8"))) {
                w.println("/* Function: " + name + " Address: " + f.getEntryPoint() + " */");
                w.println(code);
            }
            n++;
            if (n % 500 == 0) println("exported " + n);
        }
        println("DONE exported " + n);
    }
}
