--------------------------------------------------------------------------------
--  alu8.vhd  -  8-bit ALU: ADD, SUB, AND (and PASS for LOAD)
--  Author : Fawaz Saeed Al Munashit
--
--  op = 00  ADD  : y = a + b          carry = carry out of bit 7
--  op = 01  SUB  : y = a - b          computed as a + (not b) + 1;
--                                      carry = carry out = 1 when a >= b
--                                      (no borrow), 0 when a < b (borrow)
--  op = 10  AND  : y = a and b        carry = 0
--  op = 11  PASS : y = b              carry = 0  (used by LOAD)
--  zero = 1 when y = 0x00 (all operations)
--  Purely combinational.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity alu8 is
  port (
    a     : in  std_logic_vector(7 downto 0);   -- accumulator
    b     : in  std_logic_vector(7 downto 0);   -- memory operand
    op    : in  std_logic_vector(1 downto 0);
    y     : out std_logic_vector(7 downto 0);
    zero  : out std_logic;
    carry : out std_logic);
end entity alu8;

architecture behavioral of alu8 is
begin
  process (a, b, op)
    variable sum : unsigned(8 downto 0);
    variable r   : std_logic_vector(7 downto 0);
    variable c   : std_logic;
  begin
    case op is
      when "00" =>                                    -- ADD
        sum := unsigned('0' & a) + unsigned('0' & b);
        r   := std_logic_vector(sum(7 downto 0));
        c   := sum(8);
      when "01" =>                                    -- SUB = a + not b + 1
        sum := unsigned('0' & a) + unsigned('0' & (not b)) + 1;
        r   := std_logic_vector(sum(7 downto 0));
        c   := sum(8);
      when "10" =>                                    -- AND
        r   := a and b;
        c   := '0';
      when others =>                                  -- PASS b (LOAD)
        r   := b;
        c   := '0';
    end case;

    y     <= r;
    carry <= c;
    if r = "00000000" then
      zero <= '1';
    else
      zero <= '0';
    end if;
  end process;
end architecture behavioral;
