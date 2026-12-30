--------------------------------------------------------------------------------
--  computer_top.vhd  -  accumulator computer (top level)
--  Author : Fawaz Saeed Al Munashit
--
--  PC -> ROM -> IR -> controller / datapath (RAM, ALU, AC)
--  Single clock, synchronous active-high reset.
--
--  Debug memory port (dbg_*): models the In-System Memory Content Editor.
--  When dbg_en = '1' it takes over the single RAM port so a testbench can
--  read or write any RAM word (used only while the CPU is halted or in
--  reset). The inputs have default values, so it can be left unconnected:
--  with dbg_en = '0' the RAM port belongs to the CPU.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;
use work.rom_image_pkg.all;

entity computer_top is
  generic (
    PROGRAM : rom_array_t := TEST_PROGRAM);           -- ROM image
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;                         -- synchronous, active high
    halt     : out std_logic;
    PC_out   : out std_logic_vector(7 downto 0);
    AC_out   : out std_logic_vector(7 downto 0);
    -- debug memory port (simulation / In-System Memory Content Editor model)
    dbg_en   : in  std_logic := '0';
    dbg_we   : in  std_logic := '0';
    dbg_addr : in  std_logic_vector(7 downto 0) := (others => '0');
    dbg_din  : in  std_logic_vector(7 downto 0) := (others => '0');
    dbg_dout : out std_logic_vector(7 downto 0));
end entity computer_top;

architecture structural of computer_top is
  signal pc_q       : std_logic_vector(7 downto 0);
  signal rom_q      : std_logic_vector(11 downto 0);
  signal ir_q       : std_logic_vector(11 downto 0);
  signal ac_q       : std_logic_vector(7 downto 0);
  signal alu_y      : std_logic_vector(7 downto 0);
  signal alu_zero   : std_logic;
  signal alu_carry  : std_logic;
  signal z_flag     : std_logic;
  signal c_flag     : std_logic;
  signal ram_dout   : std_logic_vector(7 downto 0);
  signal ram_we     : std_logic;
  signal ram_addr   : std_logic_vector(7 downto 0);
  signal ram_din    : std_logic_vector(7 downto 0);
  signal cpu_ram_we : std_logic;
  signal ir_load    : std_logic;
  signal pc_inc     : std_logic;
  signal pc_load    : std_logic;
  signal ac_load    : std_logic;
  signal alu_op     : std_logic_vector(1 downto 0);
  signal halt_i     : std_logic;
begin

  u_pc : entity work.pc
    port map (clk => clk, rst => rst, inc => pc_inc, load => pc_load,
              d => ir_q(7 downto 0), q => pc_q);

  u_rom : entity work.rom_256x12
    generic map (IMAGE => PROGRAM)
    port map (addr => pc_q, dout => rom_q);

  u_ir : entity work.ir
    port map (clk => clk, rst => rst, load => ir_load, d => rom_q, q => ir_q);

  u_ctrl : entity work.controller
    port map (clk => clk, rst => rst, opcode => ir_q(11 downto 8),
              zero => z_flag, ir_load => ir_load, pc_inc => pc_inc,
              pc_load => pc_load, ac_load => ac_load, alu_op => alu_op,
              ram_we => cpu_ram_we, halt_o => halt_i);

  -- single RAM port: CPU, or the debug port when dbg_en = '1'
  ram_we   <= dbg_we   when dbg_en = '1' else cpu_ram_we;
  ram_addr <= dbg_addr when dbg_en = '1' else ir_q(7 downto 0);
  ram_din  <= dbg_din  when dbg_en = '1' else ac_q;

  u_ram : entity work.ram_256x8
    generic map (INIT => ram_image(PROGRAM))
    port map (clk => clk, we => ram_we, addr => ram_addr, din => ram_din,
              dout => ram_dout);

  u_alu : entity work.alu8
    port map (a => ac_q, b => ram_dout, op => alu_op, y => alu_y,
              zero => alu_zero, carry => alu_carry);

  u_ac : entity work.ac_reg
    port map (clk => clk, rst => rst, load => ac_load, d => alu_y,
              z_in => alu_zero, c_in => alu_carry, q => ac_q,
              z => z_flag, c => c_flag);

  halt     <= halt_i;
  PC_out   <= pc_q;
  AC_out   <= ac_q;
  dbg_dout <= ram_dout;

end architecture structural;
