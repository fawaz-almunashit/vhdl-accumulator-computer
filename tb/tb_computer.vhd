--------------------------------------------------------------------------------
--  tb_computer.vhd  -  self-checking system testbench for computer_top
--  Author : Fawaz Saeed Al Munashit
--
--  1) Runs the required test program until halt = '1' (timeout guard of
--     2000 clock cycles) and asserts M[0x20] = 150 (0x96), M[0x21] = 125
--     (0x7D), the copied data at 0x10-0x14 and that HLT really stops.
--  2) In-system memory modification (models the In-System Memory Content
--     Editor): a testbench-only procedure writes a new value into RAM
--     mid-simulation, the program is re-run from PC = 0 and the new results
--     are asserted.
--  3) Extra: a second computer runs an instruction-coverage program
--     (AND, JZ taken / not taken, JMP, NOP, ADD with carry).
--  RAM is read and written through the debug memory port of computer_top.
--  Prints PASS/FAIL per test case, memory dumps and a final summary line.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.cpu_pkg.all;
use work.rom_image_pkg.all;

entity tb_computer is
end entity tb_computer;

architecture sim of tb_computer is
  constant T              : time    := 20 ns;    -- 50 MHz clock
  constant TIMEOUT_CYCLES : natural := 2000;

  signal clk  : std_logic := '0';
  signal done : boolean   := false;

  -- computer 1: required test program
  signal rst      : std_logic := '1';
  signal halt     : std_logic;
  signal pc_out   : std_logic_vector(7 downto 0);
  signal ac_out   : std_logic_vector(7 downto 0);
  signal dbg_en   : std_logic := '0';
  signal dbg_we   : std_logic := '0';
  signal dbg_addr : std_logic_vector(7 downto 0) := (others => '0');
  signal dbg_din  : std_logic_vector(7 downto 0) := (others => '0');
  signal dbg_dout : std_logic_vector(7 downto 0);

  -- computer 2: instruction-coverage program
  signal rst2      : std_logic := '1';
  signal halt2     : std_logic;
  signal pc2_out   : std_logic_vector(7 downto 0);
  signal ac2_out   : std_logic_vector(7 downto 0);
  signal dbg2_en   : std_logic := '0';
  signal dbg2_addr : std_logic_vector(7 downto 0) := (others => '0');
  signal dbg2_dout : std_logic_vector(7 downto 0);
begin

  clk_gen : process
  begin
    while not done loop
      clk <= '0'; wait for T/2;
      clk <= '1'; wait for T/2;
    end loop;
    wait;
  end process;

  dut : entity work.computer_top
    generic map (PROGRAM => TEST_PROGRAM)
    port map (clk => clk, rst => rst, halt => halt, PC_out => pc_out,
              AC_out => ac_out, dbg_en => dbg_en, dbg_we => dbg_we,
              dbg_addr => dbg_addr, dbg_din => dbg_din, dbg_dout => dbg_dout);

  dut_isa : entity work.computer_top
    generic map (PROGRAM => ISA_PROGRAM)
    port map (clk => clk, rst => rst2, halt => halt2, PC_out => pc2_out,
              AC_out => ac2_out, dbg_en => dbg2_en, dbg_addr => dbg2_addr,
              dbg_dout => dbg2_dout);

  stim : process
    variable n_pass : natural := 0;
    variable n_fail : natural := 0;
    variable cycles : natural;
    variable v      : std_logic_vector(7 downto 0);
    variable w      : std_logic_vector(7 downto 0);
    variable ok     : boolean;
    variable pc_hold: std_logic_vector(7 downto 0);

    procedure print (s : string) is
      variable l : line;
    begin
      write(l, s);
      writeline(output, l);
    end procedure;

    impure function ns_now return string is   -- calls NOW, so impure
    begin
      return integer'image(now / 1 ns) & " ns";
    end function;

    procedure check (name : string; pass : boolean; detail : string) is
    begin
      if pass then
        n_pass := n_pass + 1;
        print("PASS  " & name & " : " & detail);
      else
        n_fail := n_fail + 1;
        print("FAIL  " & name & " : " & detail);
        assert false report "tb_computer: " & name & " FAILED" severity error;
      end if;
    end procedure;

    function hx (n : natural) return string is
    begin
      return to_hex(std_logic_vector(to_unsigned(n, 8)));
    end function;

    function dec (x : std_logic_vector(7 downto 0)) return string is
    begin
      return integer'image(to_integer(unsigned(x)));
    end function;

    function dec3 (x : std_logic_vector(7 downto 0)) return string is
      constant s : string := integer'image(to_integer(unsigned(x)));
    begin
      if s'length = 1 then return "  " & s;
      elsif s'length = 2 then return " " & s;
      else return s;
      end if;
    end function;

    -- synchronous reset of computer 1: rst high for two rising edges
    procedure reset_cpu is
    begin
      wait until falling_edge(clk);
      rst <= '1';
      wait until falling_edge(clk);
      wait until falling_edge(clk);
      rst <= '0';
    end procedure;

    -- count clock cycles until halt = '1' or the timeout guard is reached
    procedure run_until_halt (n : out natural) is
      variable k : natural := 0;
    begin
      while halt /= '1' and k < TIMEOUT_CYCLES loop
        wait until rising_edge(clk);
        k := k + 1;
      end loop;
      wait for 1 ns;
      n := k;
    end procedure;

    -- testbench-only RAM access through the debug port (one clock each)
    procedure mem_read (a : natural; d : out std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      dbg_en <= '1'; dbg_we <= '0'; dbg_addr <= std_logic_vector(to_unsigned(a, 8));
      wait until rising_edge(clk);                 -- synchronous read
      wait for 1 ns;
      d := dbg_dout;
      wait until falling_edge(clk);
      dbg_en <= '0';
    end procedure;

    -- In-System Memory Content Editor model: write one RAM word
    procedure mem_write (a : natural; d : std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      dbg_en <= '1'; dbg_we <= '1';
      dbg_addr <= std_logic_vector(to_unsigned(a, 8)); dbg_din <= d;
      wait until rising_edge(clk);                 -- synchronous write
      wait until falling_edge(clk);
      dbg_we <= '0'; dbg_en <= '0';
    end procedure;

    procedure mem2_read (a : natural; d : out std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      dbg2_en <= '1'; dbg2_addr <= std_logic_vector(to_unsigned(a, 8));
      wait until rising_edge(clk);
      wait for 1 ns;
      d := dbg2_dout;
      wait until falling_edge(clk);
      dbg2_en <= '0';
    end procedure;

    procedure dump_line (a : natural; note : string) is
      variable x : std_logic_vector(7 downto 0);
    begin
      mem_read(a, x);
      print("  0x" & hx(a) & " : 0x" & to_hex(x) & "  (" & dec3(x) & ")   " & note);
    end procedure;

    procedure memory_dump (title : string) is
    begin
      print("---------------- MEMORY DUMP: " & title & " ----------------");
      print("  addr : data  (dec)   contents");
      dump_line(16#10#, "data[0]  (copied by the program)");
      dump_line(16#11#, "data[1]");
      dump_line(16#12#, "data[2]");
      dump_line(16#13#, "data[3]");
      dump_line(16#14#, "data[4]");
      dump_line(16#20#, "sum");
      dump_line(16#21#, "sum - M[0xF5]");
      dump_line(16#F0#, "initial-data table (RAM power-up contents)");
      dump_line(16#F1#, "");
      dump_line(16#F2#, "");
      dump_line(16#F3#, "");
      dump_line(16#F4#, "");
      dump_line(16#F5#, "value subtracted (0x19 = 25)");
      print("--------------------------------------------------------------");
    end procedure;

    type byte_list_t is array (0 to 4) of std_logic_vector(7 downto 0);
    constant DATA : byte_list_t := (x"0A", x"14", x"1E", x"28", x"32");

  begin
    print("==============================================================");
    print(" tb_computer : accumulator computer, required test program");
    print("==============================================================");

    ----------------------------------------------------------------------------
    -- Part 1: required test program
    ----------------------------------------------------------------------------
    reset_cpu;
    print("[" & ns_now & "] reset released, running from PC = 0x" & to_hex(pc_out));
    run_until_halt(cycles);
    check("T1  program reaches HLT", halt = '1',
          "halt = 1 after " & integer'image(cycles) & " clock cycles at "
          & ns_now & " (timeout guard " & integer'image(TIMEOUT_CYCLES) & ")");
    check("T2  final PC and AC", pc_out = x"13" and ac_out = x"7D",
          "PC_out = 0x" & to_hex(pc_out) & ", AC_out = 0x" & to_hex(ac_out)
          & " = " & dec(ac_out));

    mem_read(16#20#, v);
    check("T3  M[0x20] = 150", v = x"96",
          "M[0x20] = 0x" & to_hex(v) & " = " & dec(v) & " (expected 0x96 = 150)");
    mem_read(16#21#, v);
    check("T4  M[0x21] = 125", v = x"7D",
          "M[0x21] = 0x" & to_hex(v) & " = " & dec(v) & " (expected 0x7D = 125)");

    ok := true;
    for i in 0 to 4 loop
      mem_read(16#10# + i, v);
      ok := ok and v = DATA(i);
    end loop;
    check("T5  data at 0x10-0x14", ok, "10, 20, 30, 40, 50 stored by the program");

    pc_hold := pc_out;
    for i in 1 to 20 loop
      wait until rising_edge(clk);
    end loop;
    wait for 1 ns;
    check("T6  HLT stops execution", halt = '1' and pc_out = pc_hold,
          "PC frozen at 0x" & to_hex(pc_out) & " for 20 more cycles");

    memory_dump("after first run");

    ----------------------------------------------------------------------------
    -- Part 2: in-system memory modification, then re-run from PC = 0
    ----------------------------------------------------------------------------
    print("[" & ns_now & "] In-System Memory Content Editor model: write M[0xF4] <- 0x3C (60)");
    mem_read(16#F4#, w);
    mem_write(16#F4#, x"3C");
    mem_read(16#F4#, v);
    check("T7  in-system write of RAM", v = x"3C",
          "M[0xF4] changed 0x" & to_hex(w) & " -> 0x" & to_hex(v)
          & " (data[4]: 50 -> 60) while the simulation runs");

    reset_cpu;
    print("[" & ns_now & "] re-run from PC = 0x" & to_hex(pc_out));
    run_until_halt(cycles);
    check("T8  re-run reaches HLT", halt = '1',
          "halt = 1 after " & integer'image(cycles) & " clock cycles");
    mem_read(16#14#, v);
    check("T9  new data[4]", v = x"3C",
          "M[0x14] = 0x" & to_hex(v) & " = " & dec(v));
    mem_read(16#20#, v);
    check("T10 new sum", v = x"A0",
          "M[0x20] = 0x" & to_hex(v) & " = " & dec(v) & " (was 150, expected 160)");
    mem_read(16#21#, v);
    check("T11 new result", v = x"87",
          "M[0x21] = 0x" & to_hex(v) & " = " & dec(v) & " (was 125, expected 135)");

    memory_dump("after in-system edit and re-run");

    ----------------------------------------------------------------------------
    -- Part 3: instruction coverage (second computer, ISA_PROGRAM)
    ----------------------------------------------------------------------------
    print("[" & ns_now & "] instruction-coverage program on a second computer");
    wait until falling_edge(clk);
    rst2 <= '1';
    wait until falling_edge(clk);
    wait until falling_edge(clk);
    rst2 <= '0';
    cycles := 0;
    while halt2 /= '1' and cycles < TIMEOUT_CYCLES loop
      wait until rising_edge(clk);
      cycles := cycles + 1;
    end loop;
    wait for 1 ns;
    check("T12 coverage program halts", halt2 = '1' and pc2_out = x"12",
          "halt after " & integer'image(cycles) & " cycles, PC_out = 0x" & to_hex(pc2_out));
    mem2_read(16#30#, v);
    check("T13 AND", v = x"02", "0x0A and 0x06 = 0x" & to_hex(v));
    mem2_read(16#31#, v);
    check("T14 JZ taken, JZ not taken, JMP", v = x"00",
          "skipped STOREs never wrote M[0x31] (= 0x" & to_hex(v) & ")");
    mem2_read(16#32#, v);
    check("T15 ADD wrap-around", v = x"10" and ac2_out = x"10",
          "0xF0 + 0x20 = 0x" & to_hex(v) & " (carry out)");
    mem2_read(16#F1#, v);
    check("T16 undefined opcode = NOP", v = x"06",
          "opcode 1000 left M[0xF1] = 0x" & to_hex(v));

    print("--------------------------------------------------------------");
    print("SUMMARY tb_computer : " & integer'image(n_pass + n_fail) & " test cases, "
          & integer'image(n_pass) & " PASS, " & integer'image(n_fail) & " FAIL");
    if n_fail = 0 then
      print("RESULT  tb_computer : ALL TESTS PASSED");
    else
      print("RESULT  tb_computer : SOME TESTS FAILED");
    end if;
    print("==============================================================");
    done <= true;
    wait;
  end process;

end architecture sim;
