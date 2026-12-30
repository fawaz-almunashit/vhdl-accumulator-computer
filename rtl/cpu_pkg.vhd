--------------------------------------------------------------------------------
--  cpu_pkg.vhd
--  8-Bit Accumulator Computer in VHDL
--  Author : Fawaz Saeed Al Munashit
--
--  Shared definitions used by the design and the testbenches:
--  word and memory types, instruction opcodes, ALU operation codes and a few
--  helper functions. Synthesizable VHDL (IEEE 1076-1993 or later).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package cpu_pkg is

  subtype byte_t   is std_logic_vector(7 downto 0);    -- RAM word, AC, PC
  subtype instr_t  is std_logic_vector(11 downto 0);   -- ROM word, IR
  subtype opcode_t is std_logic_vector(3 downto 0);    -- IR[11:8]

  type ram_array_t is array (0 to 255) of byte_t;      -- 256 x 8
  type rom_array_t is array (0 to 255) of instr_t;     -- 256 x 12

  -- Instruction format (12 bits): [11:8] opcode, [7:0] address
  constant OP_LOAD  : opcode_t := "0000";  -- AC <- M[addr]
  constant OP_STORE : opcode_t := "0001";  -- M[addr] <- AC
  constant OP_ADD   : opcode_t := "0010";  -- AC <- AC + M[addr]
  constant OP_SUB   : opcode_t := "0011";  -- AC <- AC - M[addr]
  constant OP_AND   : opcode_t := "0100";  -- AC <- AC and M[addr]
  constant OP_JMP   : opcode_t := "0101";  -- PC <- addr
  constant OP_JZ    : opcode_t := "0110";  -- PC <- addr if AC = 0
  constant OP_HLT   : opcode_t := "0111";  -- stop execution
  -- opcodes 1000 .. 1111 are treated as NOP

  constant HLT_WORD : instr_t := "011100000000";      -- 0x700
  constant NOP_WORD : instr_t := "111100000000";      -- 0xF00

  -- ALU operation select (driven by the controller)
  constant ALU_ADD  : std_logic_vector(1 downto 0) := "00";
  constant ALU_SUB  : std_logic_vector(1 downto 0) := "01";
  constant ALU_AND  : std_logic_vector(1 downto 0) := "10";
  constant ALU_PASS : std_logic_vector(1 downto 0) := "11";  -- y = b (LOAD)

  -- Initial-data table.
  -- ROM words 0xF0..0xFF whose opcode is 1111 (a NOP, so they can never act
  -- as instructions) carry an 8-bit data value in bits [7:0]. These values
  -- are the power-up contents of the RAM at the same addresses, which is the
  -- behavioral equivalent of a memory initialization (.mif) file.
  constant DATA_BASE : natural := 16#F0#;

  -- RAM power-up image extracted from the ROM data table
  function ram_image (rom : rom_array_t) return ram_array_t;

  -- Simulation and report helpers (they generate no hardware)
  function to_hex   (v : std_logic_vector) return string;
  function mnemonic (op : opcode_t) return string;

end package cpu_pkg;

package body cpu_pkg is

  function ram_image (rom : rom_array_t) return ram_array_t is
    variable ram : ram_array_t := (others => (others => '0'));
  begin
    for a in DATA_BASE to 255 loop
      if rom(a)(11 downto 8) = "1111" then
        ram(a) := rom(a)(7 downto 0);
      end if;
    end loop;
    return ram;
  end function ram_image;

  function to_hex (v : std_logic_vector) return string is
    constant DIGITS : string(1 to 16) := "0123456789ABCDEF";
    constant N      : natural := (v'length + 3) / 4;
    variable padded : std_logic_vector(4*N - 1 downto 0) := (others => '0');
    variable nibble : std_logic_vector(3 downto 0);
    variable s      : string(1 to N);
  begin
    padded(v'length - 1 downto 0) := v;
    for i in 0 to N - 1 loop
      nibble := padded(4*N - 1 - 4*i downto 4*N - 4 - 4*i);
      if is_x(nibble) then
        s(i + 1) := 'X';
      else
        s(i + 1) := DIGITS(to_integer(unsigned(nibble)) + 1);
      end if;
    end loop;
    return s;
  end function to_hex;

  function mnemonic (op : opcode_t) return string is
  begin
    case op is
      when "0000" => return "LOAD ";
      when "0001" => return "STORE";
      when "0010" => return "ADD  ";
      when "0011" => return "SUB  ";
      when "0100" => return "AND  ";
      when "0101" => return "JMP  ";
      when "0110" => return "JZ   ";
      when "0111" => return "HLT  ";
      when others => return "NOP  ";
    end case;
  end function mnemonic;

end package body cpu_pkg;
