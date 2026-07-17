-- iC-Haus
-- Projekt    : dlib
-- Redesign   :
-- Bearbeiter : sz
-- Name       : Generic library

library ieee;
use ieee.std_logic_1164.all;
package dlib_vcomponents is

  component icgO
    port(
      C  :  in std_logic;
      CE :  in std_logic;
      GC : out std_logic
    );
  end component;

  component icgl
    port(
      C  : in  std_logic;
      CE : in  std_logic;
      GC : out std_logic
    );
  end component;

end dlib_vcomponents;
