#include <memory>
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "VCdcFifoTb.h" // generated from verilating the SystemVeriolg file

int main(int argc, char **argv) {
    const int N_TEST_WORDS = 100; 
    const int SIMULATION_TIME = 1000 * N_TEST_WORDS; 
    const std::unique_ptr<VerilatedContext> verilatedContext{new VerilatedContext};
    verilatedContext->commandArgs(argc, argv);
    verilatedContext->traceEverOn(true);
    const std::unique_ptr<VerilatedVcdC> verilatedVcdC{new VerilatedVcdC};
    const std::unique_ptr<VCdcFifoTb> cdcFifo{new VCdcFifoTb{verilatedContext.get()}};
    while (verilatedContext->time() < SIMULATION_TIME && !verilatedContext->gotFinish()) {
        verilatedContext->timeInc(1);
        cdcFifo->eval();
    }
    return 0;
}
