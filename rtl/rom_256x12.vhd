--------------------------------------------------------------------------------
--  rom_256x12.vhd  -  256 x 12 instruction ROM (behavioral)
--  Author : Fawaz Saeed Al Munashit
--
--  * Contents come from a VHDL constant array (no file I/O).
--  * Asynchronous read: dout follows addr with no clock.
--  * Package rom_image_pkg (first unit of this file) holds the program
--    images. TEST_PROGRAM is the required test program followed by its
--    initial-data table at 0xF0-0xF5 (opcode 1111 = NOP, value in bits 7..0).
--  * Every unused location holds HLT (0x700), so a runaway program counter
--    stops the machine instead of executing garbage.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.cpu_pkg.all;

package rom_image_pkg is

  ------------------------------------------------------------------------------
  -- Required test program
  --   1) store 10, 20, 30, 40, 50 at data addresses 0x10-0x14
  --   2) M[0x20] <- sum            = 150 (0x96)
  --   3) M[0x21] <- sum - 25 (0x19) = 125 (0x7D)
  --   4) HLT
  -- The ISA has no load-immediate instruction, so the constants are read from
  -- the initial-data table (RAM power-up contents at 0xF0-0xF5).
  ------------------------------------------------------------------------------
  constant TEST_PROGRAM : rom_array_t := (
    16#00# => x"0F0",   -- LOAD  0xF0   AC <- 10
    16#01# => x"110",   -- STORE 0x10   M[0x10] <- 10
    16#02# => x"0F1",   -- LOAD  0xF1   AC <- 20
    16#03# => x"111",   -- STORE 0x11   M[0x11] <- 20
    16#04# => x"0F2",   -- LOAD  0xF2   AC <- 30
    16#05# => x"112",   -- STORE 0x12   M[0x12] <- 30
    16#06# => x"0F3",   -- LOAD  0xF3   AC <- 40
    16#07# => x"113",   -- STORE 0x13   M[0x13] <- 40
    16#08# => x"0F4",   -- LOAD  0xF4   AC <- 50
    16#09# => x"114",   -- STORE 0x14   M[0x14] <- 50
    16#0A# => x"010",   -- LOAD  0x10   AC <- 10
    16#0B# => x"211",   -- ADD   0x11   AC <- 30
    16#0C# => x"212",   -- ADD   0x12   AC <- 60
    16#0D# => x"213",   -- ADD   0x13   AC <- 100
    16#0E# => x"214",   -- ADD   0x14   AC <- 150
    16#0F# => x"120",   -- STORE 0x20   M[0x20] <- 150 (0x96)
    16#10# => x"3F5",   -- SUB   0xF5   AC <- 150 - 25 = 125
    16#11# => x"121",   -- STORE 0x21   M[0x21] <- 125 (0x7D)
    16#12# => x"700",   -- HLT
    -- initial-data table (NOP-coded words, value in bits 7..0)
    16#F0# => x"F0A",   -- 10
    16#F1# => x"F14",   -- 20
    16#F2# => x"F1E",   -- 30
    16#F3# => x"F28",   -- 40
    16#F4# => x"F32",   -- 50
    16#F5# => x"F19",   -- 25 (0x19), subtracted from the sum
    others => x"700");  -- unused locations: HLT

  ------------------------------------------------------------------------------
  -- Extra program (verification only): exercises AND, JZ taken / not taken,
  -- JMP, an undefined opcode (NOP) and an ADD that wraps around with carry.
  -- Expected: M[0x30] = 0x02, M[0x31] = 0x00, M[0x32] = 0x10, M[0xF1] = 0x06.
  ------------------------------------------------------------------------------
  constant ISA_PROGRAM : rom_array_t := (
    16#00# => x"0F0",   -- LOAD  0xF0   AC <- 0x0A
    16#01# => x"4F1",   -- AND   0xF1   AC <- 0x0A and 0x06 = 0x02
    16#02# => x"130",   -- STORE 0x30   M[0x30] <- 0x02
    16#03# => x"610",   -- JZ    0x10   AC /= 0 : not taken
    16#04# => x"330",   -- SUB   0x30   AC <- 0x02 - 0x02 = 0x00 (Z = 1)
    16#05# => x"609",   -- JZ    0x09   AC = 0  : taken
    16#06# => x"0F0",   -- LOAD  0xF0   (must be skipped)
    16#07# => x"131",   -- STORE 0x31   (must be skipped)
    16#08# => x"700",   -- HLT          (must be skipped)
    16#09# => x"50D",   -- JMP   0x0D
    16#0A# => x"0F0",   -- LOAD  0xF0   (must be skipped)
    16#0B# => x"131",   -- STORE 0x31   (must be skipped)
    16#0C# => x"700",   -- HLT          (must be skipped)
    16#0D# => x"8F1",   -- opcode 1000  NOP (must not touch M[0xF1])
    16#0E# => x"0F2",   -- LOAD  0xF2   AC <- 0xF0
    16#0F# => x"2F3",   -- ADD   0xF3   AC <- 0xF0 + 0x20 = 0x10, carry = 1
    16#10# => x"132",   -- STORE 0x32   M[0x32] <- 0x10
    16#11# => x"700",   -- HLT
    16#F0# => x"F0A",   -- data 0x0A
    16#F1# => x"F06",   -- data 0x06
    16#F2# => x"FF0",   -- data 0xF0
    16#F3# => x"F20",   -- data 0x20
    others => x"700");

end package rom_image_pkg;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.cpu_pkg.all;
use work.rom_image_pkg.all;

entity rom_256x12 is
  generic (
    IMAGE : rom_array_t := TEST_PROGRAM);           -- ROM contents
  port (
    addr : in  std_logic_vector(7 downto 0);
    dout : out std_logic_vector(11 downto 0));
end entity rom_256x12;

architecture behavioral of rom_256x12 is
  constant ROM : rom_array_t := IMAGE;              -- constant array
begin
  dout <= ROM(to_integer(unsigned(addr)));          -- asynchronous read
end architecture behavioral;
