-- iC-Haus
-- Projekt    : dlib
-- Redesign   :
-- Bearbeiter : sz
-- Name       : Generic library

library ieee;
use ieee.std_logic_1164.all;
entity icgo is
  port(
    C  :  in std_logic;
    CE :  in std_logic;
    GC : out std_logic
  );
end icgo;

library ieee;
use ieee.std_logic_1164.all;
entity icgl is
  port(
    C  : in  std_logic;
    CE : in  std_logic;
    GC : out std_logic
  );
end icgl;
