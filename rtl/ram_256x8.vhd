--------------------------------------------------------------------------------
--  ram_256x8.vhd  -  256 x 8 single-port RAM (behavioral, synthesizable)
--  Author : Fawaz Saeed Al Munashit
--
--  * Synchronous write: we, addr and din are sampled on the rising edge.
--  * Synchronous read : dout is registered on the rising edge, so a read
--                       takes one clock (data appear after the edge).
--  * READ-DURING-WRITE BEHAVIOR (same address, same edge): READ-OLD.
--      When we = '1', dout shows the OLD contents of addr after that edge;
--      the new value is returned from the next edge on. The read uses the
--      memory value from before the edge, because a signal assignment only
--      takes effect after the process has finished. This matches the
--      "old data" read-during-write mode of a Cyclone IV M9K block.
--  * INIT gives the power-up contents (equivalent to a .mif file).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;

entity ram_256x8 is
  generic (
    INIT : ram_array_t := (others => (others => '0')));  -- power-up contents
  port (
    clk  : in  std_logic;
    we   : in  std_logic;
    addr : in  std_logic_vector(7 downto 0);
    din  : in  std_logic_vector(7 downto 0);
    dout : out std_logic_vector(7 downto 0));
end entity ram_256x8;

architecture behavioral of ram_256x8 is
  signal mem    : ram_array_t := INIT;
  signal dout_r : std_logic_vector(7 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if we = '1' then
        mem(to_integer(unsigned(addr))) <= din;      -- synchronous write
      end if;
      dout_r <= mem(to_integer(unsigned(addr)));     -- synchronous read (read-old)
    end if;
  end process;

  dout <= dout_r;
end architecture behavioral;
