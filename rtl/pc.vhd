--------------------------------------------------------------------------------
--  pc.vhd  -  8-bit program counter
--  Author : Fawaz Saeed Al Munashit
--
--  * Synchronous, active-high reset to 0x00.
--  * load = '1': PC <- d (jump target), has priority over inc.
--  * inc  = '1': PC <- PC + 1 (wraps from 0xFF to 0x00).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pc is
  port (
    clk  : in  std_logic;
    rst  : in  std_logic;
    inc  : in  std_logic;
    load : in  std_logic;
    d    : in  std_logic_vector(7 downto 0);
    q    : out std_logic_vector(7 downto 0) := (others => '0'));  -- power-up value
end entity pc;

architecture rtl of pc is
  signal cnt : unsigned(7 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        cnt <= (others => '0');
      elsif load = '1' then
        cnt <= unsigned(d);
      elsif inc = '1' then
        cnt <= cnt + 1;
      end if;
    end if;
  end process;

  q <= std_logic_vector(cnt);
end architecture rtl;
