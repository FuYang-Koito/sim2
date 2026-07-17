-- This file comes bundled with MB101.  There is another version with the
-- architectures pld.  There the icgo is a flip-flop.  Using that will cause
-- MB101 to generate some flip-flops clocked by the write enable signal.  So we
-- use this version instead.
--
-- iC-Haus
-- Projekt    : dlib
-- Redesign   :
-- Bearbeiter : sz
-- Name       : Generic library

library ieee;
use ieee.std_logic_1164.all;

architecture syn of icgo is
begin
  process (CE, C) is
  begin
    GC <= C or not(CE);
  end process;
end syn;

architecture syn of icgl is
begin
  lSEQ: process (CE, C) is
    variable vCE : std_logic;
  begin
    if (C = '0') then
      vCE := CE;
    end if;
    GC <= vCE and C;
  end process;
end syn;
