--------------------------------------------------------------------------------
--  tb_memory.vhd  -  self-checking testbench for ram_256x8 and rom_256x12
--  Author : Fawaz Saeed Al Munashit
--
--  RAM : writes a pattern to 0x00, 0x01, 0x10 and 0xFF, reads it back and
--        asserts equality (then repeats with the inverted pattern), checks
--        that we = '0' does not write, and documents read-during-write on the
--        same address and the same clock edge (observed: READ-OLD).
--  ROM : asynchronous read, program words, initial-data table, and that every
--        unused location holds HLT.
--  Prints PASS/FAIL per test case and a final summary line.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.cpu_pkg.all;
use work.rom_image_pkg.all;

entity tb_memory is
end entity tb_memory;

architecture sim of tb_memory is
  constant T : time := 20 ns;                       -- 50 MHz clock

  signal clk  : std_logic := '0';
  signal done : boolean   := false;

  signal we   : std_logic := '0';
  signal addr : std_logic_vector(7 downto 0)  := (others => '0');
  signal din  : std_logic_vector(7 downto 0)  := (others => '0');
  signal dout : std_logic_vector(7 downto 0);

  signal rom_addr : std_logic_vector(7 downto 0) := (others => '0');
  signal rom_dout : std_logic_vector(11 downto 0);

  type addr_list_t is array (natural range <>) of natural;
  type byte_list_t is array (natural range <>) of std_logic_vector(7 downto 0);
  constant TEST_ADDR : addr_list_t(0 to 3) := (16#00#, 16#01#, 16#10#, 16#FF#);
  constant PATTERN   : byte_list_t(0 to 3) := (x"A5", x"5A", x"3C", x"C3");
begin

  clk_gen : process
  begin
    while not done loop
      clk <= '0'; wait for T/2;
      clk <= '1'; wait for T/2;
    end loop;
    wait;
  end process;

  u_ram : entity work.ram_256x8
    port map (clk => clk, we => we, addr => addr, din => din, dout => dout);

  u_rom : entity work.rom_256x12
    port map (addr => rom_addr, dout => rom_dout);

  stim : process
    variable n_pass : natural := 0;
    variable n_fail : natural := 0;
    variable v      : std_logic_vector(7 downto 0);
    variable ok     : boolean;
    variable cnt    : natural;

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
        assert false report "tb_memory: " & name & " FAILED" severity error;
      end if;
    end procedure;

    function hx (n : natural) return string is
    begin
      return to_hex(std_logic_vector(to_unsigned(n, 8)));
    end function;

    -- one synchronous write (inputs change on the falling edge)
    procedure ram_write (a : natural; d : std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      we <= '1'; addr <= std_logic_vector(to_unsigned(a, 8)); din <= d;
      wait until falling_edge(clk);
      we <= '0';
    end procedure;

    -- one synchronous read (data valid after the next rising edge)
    procedure ram_read (a : natural; d : out std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      we <= '0'; addr <= std_logic_vector(to_unsigned(a, 8));
      wait until rising_edge(clk);
      wait for 1 ns;
      d := dout;
    end procedure;

  begin
    print("==============================================================");
    print(" tb_memory : ram_256x8 and rom_256x12");
    print("==============================================================");

    -- T1-T4: pattern write, then read back
    for i in 0 to 3 loop
      ram_write(TEST_ADDR(i), PATTERN(i));
    end loop;
    for i in 0 to 3 loop
      ram_read(TEST_ADDR(i), v);
      check("T" & integer'image(i + 1) & "  RAM write/read 0x" & hx(TEST_ADDR(i)),
            v = PATTERN(i),
            "wrote 0x" & to_hex(PATTERN(i)) & ", read 0x" & to_hex(v));
    end loop;

    -- T5: inverted pattern on the same four addresses (every bit both ways)
    for i in 0 to 3 loop
      ram_write(TEST_ADDR(i), not PATTERN(i));
    end loop;
    ok := true;
    for i in 0 to 3 loop
      ram_read(TEST_ADDR(i), v);
      ok := ok and (v = not PATTERN(i));
    end loop;
    check("T5  RAM inverted pattern", ok,
          "0x00=5A 0x01=A5 0x10=C3 0xFF=3C read back correctly");

    -- T6: we = '0' must not change the memory
    wait until falling_edge(clk);
    we <= '0'; addr <= x"01"; din <= x"FF";
    wait until falling_edge(clk);
    ram_read(16#01#, v);
    check("T6  RAM no write when we=0", v = x"A5",
          "din=0xFF with we=0, M[0x01] still 0x" & to_hex(v));

    -- T7/T8: read-during-write, same address, same rising edge
    ram_write(16#10#, x"3C");                   -- known old value
    wait until falling_edge(clk);
    we <= '1'; addr <= x"10"; din <= x"99";     -- write 0x99 and read 0x10
    wait until rising_edge(clk);
    wait for 1 ns;
    v := dout;
    check("T7  read-during-write (same edge)", v = x"3C",
          "dout = 0x" & to_hex(v) & " = OLD data -> behavior is READ-OLD");
    wait until falling_edge(clk);
    we <= '0';
    wait until rising_edge(clk);
    wait for 1 ns;
    v := dout;
    check("T8  read after that write", v = x"99",
          "next edge dout = 0x" & to_hex(v) & " = new data stored");

    -- T9: ROM asynchronous read (no clock edge between address and data)
    wait until rising_edge(clk);
    wait for 5 ns;                              -- between clock edges
    rom_addr <= x"00";
    wait for 1 ns;
    ok := rom_dout = x"0F0";
    rom_addr <= x"10";
    wait for 1 ns;
    ok := ok and rom_dout = x"3F5";
    check("T9  ROM asynchronous read", ok,
          "ROM[0x00]=0x" & to_hex(TEST_PROGRAM(0)) & " (LOAD 0xF0), ROM[0x10]=0x"
          & to_hex(rom_dout) & " (SUB 0xF5) without a clock edge");

    -- T10: program words
    ok := true;
    for a in 16#00# to 16#12# loop
      rom_addr <= std_logic_vector(to_unsigned(a, 8));
      wait for 1 ns;
      ok := ok and rom_dout = TEST_PROGRAM(a);
    end loop;
    check("T10 ROM program 0x00-0x12", ok,
          "19 instruction words match; ROM[0x12] = 0x700 (HLT)");

    -- T11: initial-data table (NOP-coded words)
    ok := true;
    for a in 16#F0# to 16#F5# loop
      rom_addr <= std_logic_vector(to_unsigned(a, 8));
      wait for 1 ns;
      ok := ok and rom_dout(11 downto 8) = "1111";
    end loop;
    rom_addr <= x"F5";
    wait for 1 ns;
    ok := ok and rom_dout(7 downto 0) = x"19";
    check("T11 ROM data table 0xF0-0xF5", ok,
          "opcode 1111 (NOP) with values 10,20,30,40,50,25");

    -- T12: every unused location holds HLT
    cnt := 0;
    for a in 0 to 255 loop
      if (a > 16#12# and a < 16#F0#) or a > 16#F5# then
        rom_addr <= std_logic_vector(to_unsigned(a, 8));
        wait for 1 ns;
        if rom_dout = HLT_WORD then
          cnt := cnt + 1;
        end if;
      end if;
    end loop;
    check("T12 ROM unused locations", cnt = 231,
          integer'image(cnt) & " of 231 unused words = 0x700 (HLT)");

    print("--------------------------------------------------------------");
    print("SUMMARY tb_memory : " & integer'image(n_pass + n_fail) & " test cases, "
          & integer'image(n_pass) & " PASS, " & integer'image(n_fail) & " FAIL");
    if n_fail = 0 then
      print("RESULT  tb_memory : ALL TESTS PASSED");
    else
      print("RESULT  tb_memory : SOME TESTS FAILED");
    end if;
    print("==============================================================");
    done <= true;
    wait;
  end process;

end architecture sim;
