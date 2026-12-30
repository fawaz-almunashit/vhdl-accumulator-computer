--------------------------------------------------------------------------------
--  controller.vhd  -  control unit (FSM: FETCH, DECODE, EXECUTE, HALT)
--  Author : Fawaz Saeed Al Munashit
--
--  Every instruction takes three clocks:
--    FETCH   : IR <- ROM[PC] (asynchronous ROM), PC <- PC + 1
--    DECODE  : IR[7:0] drives the RAM address; the synchronous RAM read
--              is captured on the edge that ends this state
--    EXECUTE : the operation is performed with the RAM data
--                LOAD/ADD/SUB/AND : AC (and Z, C) <- ALU result
--                STORE            : RAM write (M[addr] <- AC)
--                JMP              : PC <- addr
--                JZ               : PC <- addr when Z = 1 (AC = 0)
--                HLT              : next state is HALT
--                1000-1111        : NOP
--    HALT    : halt = '1'; the machine stays here until reset
--  Synchronous, active-high reset returns the FSM to FETCH.
--  All outputs have a defined value in every state (defaults below).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;

entity controller is
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;
    opcode  : in  std_logic_vector(3 downto 0);   -- IR[11:8]
    zero    : in  std_logic;                      -- Z flag (AC = 0)
    ir_load : out std_logic;
    pc_inc  : out std_logic;
    pc_load : out std_logic;
    ac_load : out std_logic;
    alu_op  : out std_logic_vector(1 downto 0);
    ram_we  : out std_logic;
    halt_o  : out std_logic);                     -- '1' in state HALT
end entity controller;

architecture fsm of controller is
  type state_t is (FETCH, DECODE, EXECUTE, HALT);
  signal state : state_t := FETCH;
begin

  -- state register and next-state logic
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        state <= FETCH;
      else
        case state is
          when FETCH   => state <= DECODE;
          when DECODE  => state <= EXECUTE;
          when EXECUTE =>
            if opcode = OP_HLT then
              state <= HALT;
            else
              state <= FETCH;
            end if;
          when HALT    => state <= HALT;
        end case;
      end if;
    end if;
  end process;

  -- output logic
  process (state, opcode, zero)
  begin
    -- defaults: every output is defined in every state
    ir_load <= '0';
    pc_inc  <= '0';
    pc_load <= '0';
    ac_load <= '0';
    alu_op  <= ALU_PASS;
    ram_we  <= '0';
    halt_o  <= '0';

    case state is
      when FETCH =>
        ir_load <= '1';
        pc_inc  <= '1';

      when DECODE =>
        null;                       -- RAM read of M[IR(7:0)] in progress

      when EXECUTE =>
        case opcode is
          when OP_LOAD  => alu_op <= ALU_PASS; ac_load <= '1';
          when OP_STORE => ram_we <= '1';
          when OP_ADD   => alu_op <= ALU_ADD;  ac_load <= '1';
          when OP_SUB   => alu_op <= ALU_SUB;  ac_load <= '1';
          when OP_AND   => alu_op <= ALU_AND;  ac_load <= '1';
          when OP_JMP   => pc_load <= '1';
          when OP_JZ    => pc_load <= zero;
          when others   => null;    -- HLT (handled by next state) and NOP
        end case;

      when HALT =>
        halt_o <= '1';
    end case;
  end process;

end architecture fsm;
