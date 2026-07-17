--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : RAM
-- Title     : Entity of Ram
--------------------------------------------------------------------------------
-- X  Sz : created
-- -----------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity ram is
  generic(
    gRamWidth                : integer;
    gRamDepth                : integer;
    gAddressWidth            : integer;
    gUseRegisteredRamInputs  : integer := 1;
    gUseRegisteredRamOutputs : integer := 1
  );
  port(
    CLK   : in  std_logic;
    NRES  : in  std_logic;
    SEL   : in  std_logic;                                         -- Select ram
    RD    : in  std_logic;                                               -- Read
    WR    : in  std_logic;                                              -- Write
    ADR   : in  std_logic_vector(gAddressWidth-1 downto 0);        -- Adressbits
    WDATA : in  std_logic_vector(gRamWidth-1 downto 0);     -- Write data to ram
    RDATA : out std_logic_vector(gRamWidth-1 downto 0)     -- Read data from ram
  );
end ram;
