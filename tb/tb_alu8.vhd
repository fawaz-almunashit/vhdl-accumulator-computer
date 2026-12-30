--------------------------------------------------------------------------------
--  tb_alu8.vhd  -  exhaustive self-checking testbench for alu8 and ac_reg
--  Author : Fawaz Saeed Al Munashit
--
--  ALU : all 256 x 256 = 65,536 operand pairs for ADD and for SUB (also AND
--        and PASS), checking the result, the carry and the zero output with
--        assertions.
--  AC  : synchronous reset, load of value and flags, hold.
--  Prints PASS/FAIL per test case and a final summary line.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.cpu_pkg.all;

entity tb_alu8 is
end entity tb_alu8;

architecture sim of tb_alu8 is
  constant T : time := 20 ns;

  signal a, b  : std_logic_vector(7 downto 0) := (others => '0');
  signal op    : std_logic_vector(1 downto 0) := ALU_ADD;
  signal y     : std_logic_vector(7 downto 0);
  signal zero  : std_logic;
  signal carry : std_logic;

  signal clk   : std_logic := '0';
  signal done  : boolean   := false;
  signal rst   : std_logic := '0';
  signal load  : std_logic := '0';
  signal d     : std_logic_vector(7 downto 0) := (others => '0');
  signal z_in  : std_logic := '0';
  signal c_in  : std_logic := '0';
  signal q     : std_logic_vector(7 downto 0);
  signal zq    : std_logic;
  signal cq    : std_logic;
begin

  clk_gen : process
  begin
    while not done loop
      clk <= '0'; wait for T/2;
      clk <= '1'; wait for T/2;
    end loop;
    wait;
  end process;

  u_alu : entity work.alu8
    port map (a => a, b => b, op => op, y => y, zero => zero, carry => carry);

  u_ac : entity work.ac_reg
    port map (clk => clk, rst => rst, load => load, d => d, z_in => z_in,
              c_in => c_in, q => q, z => zq, c => cq);

  stim : process
    variable n_pass : natural := 0;
    variable n_fail : natural := 0;
    variable errors : natural;
    variable exp_y  : natural;
    variable exp_c  : std_logic;
    variable exp_z  : std_logic;
    variable ok     : boolean;

    procedure print (s : string) is
      variable l : line;
    begin
      write(l, s);
      writeline(output, l);
    end procedure;

    procedure check (name : string; pass : boolean; detail : string) is
    begin
      if pass then
        n_pass := n_pass + 1;
        print("PASS  " & name & " : " & detail);
      else
        n_fail := n_fail + 1;
        print("FAIL  " & name & " : " & detail);
        assert false report "tb_alu8: " & name & " FAILED" severity error;
      end if;
    end procedure;

    -- apply one operation to every (a, b) pair and count mismatches
    procedure exhaustive (opc : std_logic_vector(1 downto 0); n_err : out natural) is
      variable e : natural := 0;
      variable va, vb : std_logic_vector(7 downto 0);
    begin
      op <= opc;
      for ia in 0 to 255 loop
        for ib in 0 to 255 loop
          va := std_logic_vector(to_unsigned(ia, 8));
          vb := std_logic_vector(to_unsigned(ib, 8));
          a <= va;
          b <= vb;
          wait for 1 ns;
          case opc is
            when "00" =>                                   -- ADD
              exp_y := (ia + ib) mod 256;
              if ia + ib > 255 then exp_c := '1'; else exp_c := '0'; end if;
            when "01" =>                                   -- SUB
              exp_y := (ia - ib + 256) mod 256;
              if ia >= ib then exp_c := '1'; else exp_c := '0'; end if;
            when "10" =>                                   -- AND
              exp_y := to_integer(unsigned(va and vb));
              exp_c := '0';
            when others =>                                 -- PASS
              exp_y := ib;
              exp_c := '0';
          end case;
          if exp_y = 0 then exp_z := '1'; else exp_z := '0'; end if;
          if to_integer(unsigned(y)) /= exp_y or carry /= exp_c or zero /= exp_z then
            e := e + 1;
            assert e > 3
              report "ALU mismatch: op=" & to_hex(opc) & " a=0x" & to_hex(va)
                     & " b=0x" & to_hex(vb) & " y=0x" & to_hex(y)
              severity error;
          end if;
        end loop;
      end loop;
      n_err := e;
    end procedure;

  begin
    print("==============================================================");
    print(" tb_alu8 : exhaustive ALU test and AC register test");
    print("==============================================================");

    exhaustive(ALU_ADD, errors);
    check("T1  ALU ADD exhaustive", errors = 0,
          integer'image(65536 - errors) & "/65536 pairs correct (y, carry, zero)");

    exhaustive(ALU_SUB, errors);
    check("T2  ALU SUB exhaustive", errors = 0,
          integer'image(65536 - errors) & "/65536 pairs correct (y, carry=no borrow, zero)");

    exhaustive(ALU_AND, errors);
    check("T3  ALU AND exhaustive", errors = 0,
          integer'image(65536 - errors) & "/65536 pairs correct");

    exhaustive(ALU_PASS, errors);
    check("T4  ALU PASS (LOAD) exhaustive", errors = 0,
          integer'image(65536 - errors) & "/65536 pairs correct");

    -- spot values that appear in the test program
    op <= ALU_ADD; a <= x"64"; b <= x"32"; wait for 1 ns;     -- 100 + 50
    ok := y = x"96" and carry = '0' and zero = '0';
    op <= ALU_SUB; a <= x"96"; b <= x"19"; wait for 1 ns;     -- 150 - 25
    ok := ok and y = x"7D" and carry = '1' and zero = '0';
    op <= ALU_SUB; a <= x"19"; b <= x"96"; wait for 1 ns;     -- 25 - 150
    ok := ok and y = x"83" and carry = '0';
    check("T5  ALU program values", ok,
          "100+50=0x96 (C=0), 150-25=0x7D (C=1), 25-150=0x83 (C=0, borrow)");

    -- AC register
    wait until falling_edge(clk);
    rst <= '1'; load <= '1'; d <= x"AA"; z_in <= '0'; c_in <= '1';
    wait until rising_edge(clk); wait for 1 ns;
    check("T6  AC synchronous reset", q = x"00" and zq = '1' and cq = '0',
          "reset has priority over load: AC=0x" & to_hex(q) & ", Z=1, C=0");

    wait until falling_edge(clk);
    rst <= '0'; load <= '1'; d <= x"96"; z_in <= '0'; c_in <= '1';
    wait for 1 ns;
    ok := q = x"00";                                          -- no change before the edge
    wait until rising_edge(clk); wait for 1 ns;
    check("T7  AC load value and flags", ok and q = x"96" and zq = '0' and cq = '1',
          "AC=0x" & to_hex(q) & ", Z=0, C=1 loaded on the rising edge");

    wait until falling_edge(clk);
    load <= '0'; d <= x"00"; z_in <= '1'; c_in <= '0';
    wait until rising_edge(clk); wait for 1 ns;
    check("T8  AC hold when load=0", q = x"96" and zq = '0' and cq = '1',
          "AC stays 0x" & to_hex(q));

    print("--------------------------------------------------------------");
    print("SUMMARY tb_alu8 : " & integer'image(n_pass + n_fail) & " test cases, "
          & integer'image(n_pass) & " PASS, " & integer'image(n_fail) & " FAIL");
    if n_fail = 0 then
      print("RESULT  tb_alu8 : ALL TESTS PASSED");
    else
      print("RESULT  tb_alu8 : SOME TESTS FAILED");
    end if;
    print("==============================================================");
    done <= true;
    wait;
  end process;

end architecture sim;
