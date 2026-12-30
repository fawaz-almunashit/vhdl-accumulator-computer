--------------------------------------------------------------------------------
--  ir.vhd  -  12-bit instruction register
--  Author : Fawaz Saeed Al Munashit
--
--  * Loaded from the ROM output (ROM[PC]) when load = '1' (FETCH state).
--  * Synchronous, active-high reset to 0xF00 (a NOP).
--  * q[11:8] = opcode (to the controller), q[7:0] = address (to the RAM and
--    to the PC for jumps).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity ir is
  port (
    clk  : in  std_logic;
    rst  : in  std_logic;
    load : in  std_logic;
    d    : in  std_logic_vector(11 downto 0);
    q    : out std_logic_vector(11 downto 0));
end entity ir;

architecture rtl of ir is
  signal r : std_logic_vector(11 downto 0) := x"F00";
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        r <= x"F00";
      elsif load = '1' then
        r <= d;
      end if;
    end if;
  end process;

  q <= r;
end architecture rtl;
