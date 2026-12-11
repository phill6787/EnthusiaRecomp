// Ghidra post-script round 2: worker thread + CD pump + RPC layer.
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.*;
import ghidra.program.model.address.*;
import ghidra.program.model.listing.*;
import java.io.*;

public class DecompileTargets2 extends GhidraScript {
    private static final String[] TARGETS = {
        "0x002BA690", // WSCdvdMgr worker thread entry
        "0x002BA6F0", // stream pump (called by worker)
        "0x002BA8A8", // pump helper
        "0x002E6C10", // CD read wrapper (issues sceCdRead)
        "0x002E6DF0", // CD status wrapper
        "0x002E6E88", // CD error/status wrapper (RPC cmd 0x16)
        "0x002E6BE0", // CD position query
        "0x002E61A8", // CD init/state check
        "0x002E69C0", // CD command wrapper
        "0x002E62B8", // RPC bind/check wrapper
        "0x0030E030", // RPC marshaller (sceSifCallRpc?)
        "0x0030B398", // DelayThread wrapper
        "0x0030B460", // StartThread wrapper
        "0x002BC358", // op-node producer
        "0x002BC408", // op-node helper
    };
    private PrintWriter out;

    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        out = new PrintWriter(new FileWriter(args[0]));
        AddressFactory af = currentProgram.getAddressFactory();
        DecompInterface ifc = new DecompInterface();
        ifc.openProgram(currentProgram);
        for (String t : TARGETS) {
            Address addr = af.getAddress(t);
            Function f = getFunctionAt(addr);
            if (f == null) f = getFunctionContaining(addr);
            out.println("\n\n########## TARGET " + t + " -> " +
                (f != null ? f.getName() + " @ " + f.getEntryPoint() : "NO FUNCTION") + " ##########");
            if (f != null) {
                DecompileResults res = ifc.decompileFunction(f, 120, monitor);
                out.println(res.decompileCompleted() ? res.getDecompiledFunction().getC()
                                                    : "// failed: " + res.getErrorMessage());
            }
            out.flush();
        }
        out.println("\n=== DONE ===");
        out.close();
    }
}
