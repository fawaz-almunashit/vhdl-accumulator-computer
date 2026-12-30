--------------------------------------------------------------------------------
--  ac_reg.vhd  -  8-bit accumulator with zero (Z) and carry (C) flags
--  Author : Fawaz Saeed Al Munashit
--
--  * Synchronous, active-high reset: AC = 0x00, Z = 1 (AC is zero), C = 0.
--  * load = '1': AC, Z and C are loaded together from the ALU on the
--    rising edge, so Z always describes the value held in AC.
--  * load = '0': the register holds its value.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity ac_reg is
  port (
    clk  : in  std_logic;
    rst  : in  std_logic;
    load : in  std_logic;
    d    : in  std_logic_vector(7 downto 0);    -- ALU result
    z_in : in  std_logic;                       -- ALU zero
    c_in : in  std_logic;                       -- ALU carry
    q    : out std_logic_vector(7 downto 0);    -- accumulator
    z    : out std_logic;                       -- zero flag
    c    : out std_logic);                      -- carry flag
end entity ac_reg;

architecture rtl of ac_reg is
  signal acc : std_logic_vector(7 downto 0) := (others => '0');
  signal zf  : std_logic := '1';
  signal cf  : std_logic := '0';
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        acc <= (others => '0');
        zf  <= '1';
        cf  <= '0';
      elsif load = '1' then
        acc <= d;
        zf  <= z_in;
        cf  <= c_in;
      end if;
    end if;
  end process;

  q <= acc;
  z <= zf;
  c <= cf;
end architecture rtl;
