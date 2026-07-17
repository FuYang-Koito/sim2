--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MBZ101
-- Title     : FSM Registerkommunikation
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz :  Erste Version
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity mbz101 is
  generic (
    UseRegAB : integer := 1;
    UseRegC : integer := 1;
    ClkdivRegLen : integer := 7;                          -- 0 : nicht vorhanden
    RegCountLen : integer := 6;                                  -- Mindestens 1
    BusyCountLen : integer := 12                          -- 0 : nicht vorhanden
  );
  port (
    CLK     : in std_logic;                                        -- Systemtakt
    NRES    : in std_logic;                                       -- Systemreset
    WNR      : in std_logic;                    -- Datenrichtung Registerzugriff
    REGADR   : in std_logic_vector(6 downto 0);       -- Adresse Registerzugriff
    REGNUM   : in std_logic_vector(RegCountLen-1 downto 0);    -- Byteanzahl Reg
    REGVER   : in std_logic;         -- Modusauswahl Registerzugriff (0=A,B 1=C)
    MSEL     : in std_logic;           -- Auswahl Registerzugriff(1), Befehl (0)
    SLAVEID  : in std_logic_vector(2 downto 0);     -- SlaveID (Position im Bus)
    SLSELR   : in std_logic;                        -- SL vom selektierten Kanal
    REGSEL   : in std_logic;               -- Registerbit vom selektierten Kanal
    EXECREG  : in std_logic;                      -- Instruction Registerzugriff
    INITREG  : in std_logic;                              -- Instruction Abbruch
    DISCHECK : in std_logic;   -- keine Check von REGSEL (reduziertes Protokoll)
    Q_MA     : in std_logic;                                      -- MA-Leistung
    NEXTMA   : in std_logic;                                  -- DIVREG erhoehen
    NEXTBITC : in std_logic;                    -- naechstes Regsiterbit Model C
    DOUTR    : in std_logic_vector(7 downto 0);           -- Ausgang Registerram
    FREQR    : in std_logic_vector(2 downto 0);    -- Einstellung Frequenzteiler
    MAREG    : out std_logic;                      -- Mastersignal Registermodus
    NDELAYERR: out std_logic;        -- Delay zu lang (verschiedene Anwendungen)
    NREGERR  : out std_logic;                       -- Fehler im Registerzugriff
    REGEND   : out std_logic;                   -- Registerkommunikation beendet
    D_REGEND : out std_logic;              -- Registerkommunikation wird beendet
    REGBYTES : out std_logic_vector(RegCountLen-1 downto 0);  -- richtig Uebertr
    PROCREG  : out std_logic;                     -- Registerkommunikation aktiv
    DINR     : out std_logic_vector(7 downto 0);          -- Eingang Registerram
    WRR      : out std_logic;                       -- Schreibsignal Registerram
    ADRR     : out std_logic_vector(RegCountLen-1 downto 0)   -- Adr Registerram
 );
-- synopsys translate_off
  begin
    assert (UseRegAB=0 or UseRegAB=1)
      report "UseRegAB wrong - allowed only 0 and 1!"
      severity failure;
    assert (UseRegC=0 or UseRegC=1)
      report "UseRegC wrong - allowed only 0 and 1!"
      severity failure;
    assert (RegCountLen>=1 and RegCountLen<=6)
      report "RegCountLen wrong - allowed only 1 to 6!"
      severity failure;
    assert (BusyCountLen>=0 and BusyCountLen<=12)
      report "BusyCountLen wrong - allowed only 0 to 12!"
      severity failure;
    assert (ClkdivRegLen>=0 and ClkdivRegLen<=7)
      report "ClkdivRegLen wrong - allowed only 0 to 7!"
      severity failure;
-- synopsys translate_on
end mbz101;

library ieee;
use ieee.std_logic_arith.all;
library mb;
use mb.mb.all;

architecture syn of mbz101 is

  function getBusyCountLen(BusyCountLen : integer) return natural is
  begin
    if (BusyCountLen=0) then
      return 1;
    else
      return BusyCountLen;
    end if;
  end function;

  function getClkdivRegLen(ClkdivRegLen : integer) return natural is
  begin
    if (ClkdivRegLen=0) then
      return 1;
    else
      return ClkdivRegLen;
    end if;
  end function;

  constant MaxDelay : natural := 2**12;           -- max. allowed delay (in CLK)
  subtype tSlaveID is natural range 0 to MaxSlaves-1;
  subtype tBitCount is natural range 0 to 31;
  subtype tBusyCount is natural range 0 to 2**getBusyCountLen(BusyCountLen)-1;
  subtype tClkDivReg is natural range 0 to 2**getClkdivRegLen(ClkdivRegLen)-1;
  type tMBZ101State is (sReset,         -- 000
                        sWriteAdrAB,    -- 001
                        sWriteRegAB,    -- 010
                        sReadRegAB,     -- 011
                        sWriteAdrC,     -- 100
                        sWriteRegC,     -- 101
                        sReadRegC,      -- 110
                        sEnd );         -- 111
  type tF is record -- Flip-Flops
    MBZ101STATE : tMBZ101State;
    SHIFTREG : std_logic_vector(7 downto 0);
    CRCREG : std_logic_vector(CrcBitsReg-1 downto 0);
    SEND : std_logic;
    -- COUNTER
    BITCOUNT : tBitCount;
    BUSYCOUNT : tBusyCount;
    REGCOUNT : std_logic_vector(REGBYTES'range);
    -- CLOCKDIVIDER
    CLKDIVREG : tClkDivReg;
    CLKDIVREG4 : natural range 0 to 3;                   -- clockdivider for PWM
    -- STATUS
    NREGERR : std_logic;                        -- Register-Read/Write incorrect
    NDELAYERR : std_logic;                                    -- Delay too large
  end record tF;
  signal D, Q : tF;
  -- SONSTIGE SIGNALE
begin

P101: process(NRES, CLK) -- Q
begin
  if (NRES='0') then
    Q.MBZ101STATE <= sReset;
    Q.SHIFTREG <= (others => '0');
    Q.CRCREG <= (others => '0');
    Q.SEND <= '0';
    Q.BITCOUNT <= 0;
    Q.BUSYCOUNT <= 0;
    Q.REGCOUNT <= (others => '0');
    Q.CLKDIVREG <= 0;
    Q.CLKDIVREG4 <= 0;
    Q.NDELAYERR <= '1';
    Q.NREGERR <= '1';
  elsif (rising_edge(CLK)) then
    Q <= D;
    if (BusyCountLen=0) then
      Q.BUSYCOUNT <= 0;
    end if;
    if (ClkdivRegLen=0) then
      Q.CLKDIVREG <= 0;
    end if;
  end if;
end process;

P102: process(Q, Q_MA, SLSELR, SLAVEID, REGADR, WNR, REGNUM, DOUTR, NEXTMA,
              FREQR, EXECREG, INITREG, NEXTBITC, REGVER, MSEL, REGSEL,
              DISCHECK ) -- D, MAREG
  variable vNEXTMAREG : boolean;
  variable vNEXTBITAB : boolean;
  variable vFREQRDEC : integer range 0 to 127;
begin
  D <= Q;
  WRR <= '0';
  MAREG <= Q_MA;
  vNEXTMAREG := false;
  vNEXTBITAB := false;
  case FREQR is
    when "111" =>  vFREQRDEC := 127;
    when "110" =>  vFREQRDEC :=  63;
    when "101" =>  vFREQRDEC :=  31;
    when "100" =>  vFREQRDEC :=  15;
    when "011" =>  vFREQRDEC :=   7;
    when "010" =>  vFREQRDEC :=   3;
    when "001" =>  vFREQRDEC :=   1;
    when others => vFREQRDEC :=   0;
  end case;

  if (INITREG='1') then
    D.MBZ101STATE <= sReset;
    MAREG <= '1';
    D.SHIFTREG <= (others => '-');
    D.SEND <= '-';
    D.CRCREG <= (others => '0');
    D.BITCOUNT <= 0;
    D.BUSYCOUNT <= 0;
    D.REGCOUNT <= (others => '0');
    D.CLKDIVREG <= 0;
    D.CLKDIVREG4 <= 0;
    D.NDELAYERR <= '1';
    D.NREGERR <= '1';
    vNEXTMAREG := false;
    vNEXTBITAB := false;
  else
    if (Q.MBZ101STATE=sReset or Q.MBZ101STATE=sEnd) then
      D.CLKDIVREG <= 0;
      D.CLKDIVREG4 <= 0;
      vNEXTMAREG := false;
      vNEXTBITAB := false;
    else
      if (NEXTMA='1') then
        if (Q.CLKDIVREG>=vFREQRDEC or ClkdivRegLen=0) then
          vNEXTMAREG := true;
          D.CLKDIVREG <= 0;
        else
          D.CLKDIVREG <= Q.CLKDIVREG + 1;
        end if;
      end if;
      if (vNEXTMAREG) then
        if (Q.CLKDIVREG4>=3) then
          vNEXTBITAB := true;
          D.CLKDIVREG4 <= 0;
        else
          D.CLKDIVREG4 <= Q.CLKDIVREG4 + 1;
        end if;
      end if;
    end if;

    case Q.MBZ101STATE is

      when sReset | sEnd =>
        MAREG <= '1';
        D.BUSYCOUNT <= 0;
        D.BITCOUNT <= 0;
        D.SHIFTREG <= (others => '-');
        D.SEND <= '-';
        D.CRCREG <= (others => '0');
        if (EXECREG='1') then
          if (REGVER='0') then
            D.SHIFTREG <= (7 => '1', others => '-');
            D.MBZ101STATE <= sWriteAdrAB;
            D.NDELAYERR <= '1';
            D.NREGERR <= '1';
            D.REGCOUNT <= (others => '0');
          else
            D.SHIFTREG <= (7 => MSEL, others => '-');
            D.MBZ101STATE <= sWriteAdrC;
            D.NDELAYERR <= '1';
            D.NREGERR <= '1';
            D.REGCOUNT <= (others => '0');
          end if;
        end if;

      when sWriteAdrAB =>
        if (vNEXTMAREG) then
          if (Q.CLKDIVREG4=3) then
            MAREG <= '1';
          elsif (Q.CLKDIVREG4=0) then
            if (Q.BITCOUNT<12 or Q.BITCOUNT>=16) then
              MAREG <= Q.SHIFTREG(Q.SHIFTREG'high);
            else
              MAREG <= not(Q.CRCREG(Q.CRCREG'high));
            end if;
          elsif (Q.CLKDIVREG4=2) then
            MAREG <= '0';
          end if;
        end if;

        if (vNEXTBITAB) then                    -- processing with divided clock
          D.BITCOUNT <= Q.BITCOUNT + 1;
          D.SEND <= '-';

          if (Q.BITCOUNT=0) then
            D.SHIFTREG(7 downto 5) <= SLAVEID;
            D.SHIFTREG(4 downto 0) <= (others => '-');
            D.CRCREG <= (others => '0');
          elsif (Q.BITCOUNT<=15) then
            if (Q.BITCOUNT=3) then
              D.SHIFTREG <= REGADR & WNR;
            else
              D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
            end if;
            if (Q.BITCOUNT<12) then
              D.CRCREG <= crcrek(Q.CRCREG, Q.SHIFTREG(Q.SHIFTREG'high),
                                                                 CrcPolyReg, 4);
            else
              D.CRCREG <= Q.CRCREG(Q.CRCREG'high-1 downto 0) & '0';
            end if;
            if (Q.BITCOUNT=MaxSlaves) then                    -- test of SL-wire
              if (SLSELR/='1') then -- #SLCOUNT?
                D.NREGERR <= '0';            -- SLAVEID could not be distributed
--                D.MBZ101STATE <= sEnd;
              end if;
            end if;
          elsif (Q.BITCOUNT=16) then
            D.SHIFTREG <= (7 => '1', others => '-');
            D.CRCREG <= (others => '-');
            if (WNR='1') then                                        -- WriteReg
              D.BITCOUNT <= 0;
              D.MBZ101STATE <= sWriteRegAB;
            end if;
          else                                                 -- (BITCOUNT>=16)
            D.SHIFTREG <= (others => '-');
            D.CRCREG <= (others => '-');
            D.BITCOUNT <= 0;
            if (SLSELR/='0') then                             -- no ACK/STOP-bit
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            else
              D.MBZ101STATE <= sReadRegAB;                            -- ReadReg
            end if;
          end if;
        end if;

      when sWriteRegAB =>
        if (vNEXTMAREG) then
          if (Q.CLKDIVREG4=3) then
            MAREG <= '1';
          elsif (Q.CLKDIVREG4=0) then
            if (Q.BITCOUNT<9 or Q.BITCOUNT=13) then
              MAREG <= Q.SHIFTREG(Q.SHIFTREG'high);
            else
              MAREG <= not(Q.CRCREG(Q.CRCREG'high));
            end if;
          elsif (Q.CLKDIVREG4=2) then
            MAREG <= '0';
          end if;
        end if;

        if (vNEXTBITAB) then                    -- processing with divided clock
          D.BITCOUNT <= Q.BITCOUNT + 1;
          if (Q.BITCOUNT=0) then                                     -- startbit
            D.SHIFTREG <= DOUTR;                          -- assemble next value
            D.SEND <= '-';
            D.CRCREG <= (others => '0');
            if (SLSELR/='0') then                             -- no ACK/STOP-bit
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          elsif (Q.BITCOUNT=1) then                            -- MeasureBusyReg
            if (SLSELR='1') then
              D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
              D.SEND <= Q.SHIFTREG(Q.SHIFTREG'high);
              D.CRCREG <= crcrek(Q.CRCREG, Q.SHIFTREG(Q.SHIFTREG'high),
                                                                 CrcPolyReg, 4);
              D.BUSYCOUNT <= 0;
            else
              D.BITCOUNT <= Q.BITCOUNT;                         -- wait on start
              if (Q.BUSYCOUNT<tBusyCount'high) then      -- incr. timeoutcounter
                D.BUSYCOUNT <= Q.BUSYCOUNT + 1;
              else                                                    -- timeout
                D.BUSYCOUNT <= 0;
                D.NDELAYERR <= '0';
                D.NREGERR <= '0';
                D.MBZ101STATE <= sEnd;
              end if;
            end if;
          elsif (Q.BITCOUNT=13) then
            D.SHIFTREG <= (7 => '1', others => '-');
            D.SEND <= '-';
            D.CRCREG <= (others => '-');
            if (SLSELR=Q.SEND) then                       -- check backsent data
              if (Q.REGCOUNT=REGNUM) then
                D.BITCOUNT <= 0;
                D.REGCOUNT <= (others => '0');  -- all bytes correct transmitted
                D.MBZ101STATE <= sEnd;
              else
                D.BITCOUNT <= 0;
                D.REGCOUNT <= unsigned(Q.REGCOUNT) +
                                             conv_unsigned(1,Q.REGCOUNT'length);
              end if;
            else                                          -- backsent data wrong
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          else                                                  -- (BITCOUNT<13)
            if (SLSELR=Q.SEND) then                       -- check backsent data
              D.BITCOUNT <= Q.BITCOUNT + 1;
              D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
              if (Q.BITCOUNT<9) then
                D.SEND <= Q.SHIFTREG(Q.SHIFTREG'high);
                D.CRCREG <= crcrek(Q.CRCREG, Q.SHIFTREG(Q.SHIFTREG'high),
                                                                 CrcPolyReg, 4);
              else
                D.SEND <= not(Q.CRCREG(Q.CRCREG'high));
                D.CRCREG <= Q.CRCREG(Q.CRCREG'high-1 downto 0) & '0';
              end if;
            else                                          -- backsent data wrong
              D.BITCOUNT <= 0;
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          end if;
        end if;

      when sReadRegAB =>
        if (vNEXTMAREG) then
          if (Q.CLKDIVREG4=3) then
            MAREG <= '1';
          elsif (Q.CLKDIVREG4=1 and (Q.BITCOUNT/=13 or Q.REGCOUNT/=REGNUM)) then
            MAREG <= '0';
          end if;
        end if;

        if (Q.BITCOUNT=9 and Q.CLKDIVREG4=1) then
          WRR <= '1';
        end if;
        if (vNEXTBITAB) then               -- at end of period sensing and check
          D.BITCOUNT <= Q.BITCOUNT + 1;
          D.SEND <= '-';
          if (Q.BITCOUNT=0) then
            D.SHIFTREG <= (Others => '-');
            D.CRCREG <= (others => '0');
            if (SLSELR='1') then                         -- correct slave-answer
              D.BUSYCOUNT <= 0;
            else
              D.BITCOUNT <= Q.BITCOUNT;
              if (Q.BUSYCOUNT<tBusyCount'high) then       -- no start from slave
                D.BUSYCOUNT <= Q.BUSYCOUNT + 1;
              else                                       -- not existing address
                D.BUSYCOUNT <= 0;
                D.NDELAYERR <= '0';
                D.NREGERR <= '0';
                D.MBZ101STATE <= sEnd;
              end if;
            end if;
          elsif (Q.BITCOUNT<=8) then                                 -- databits
            D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & SLSELR;
            D.CRCREG <= crcrek(Q.CRCREG, SLSELR, CrcPolyReg, 4);
          elsif (Q.BITCOUNT=13) then
            D.SHIFTREG <= (Others => '-');
            D.CRCREG <= (others => '0');
            if (crcok(Q.CRCREG) and SLSELR='0') then   -- check CRC and STOP-bit
              if (Q.REGCOUNT=REGNUM) then
                D.BITCOUNT <= 0;
                D.REGCOUNT <= (others => '0');  -- all bytes correct transmitted
                D.MBZ101STATE <= sEnd;
              else
                D.BITCOUNT <= 0;
                D.REGCOUNT <= unsigned(Q.REGCOUNT) +           -- read next byte
                                             conv_unsigned(1,Q.REGCOUNT'length);
              end if;
            else
              D.BITCOUNT <= 0;
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          else                                           -- BITCOUNT<13 CRC-bits
            D.SHIFTREG <= (Others => '-');
            D.CRCREG <= crcrek(Q.CRCREG, not(SLSELR), CrcPolyReg, 4);
          end if;
        end if;

      when sWriteAdrC =>
        if (NEXTBITC='1') then
          D.BITCOUNT <= Q.BITCOUNT + 1;
          D.SEND <= '-';
          MAREG <= Q.SHIFTREG(Q.SHIFTREG'high);

          if (Q.BITCOUNT=0) then
            if (MSEL='1') then -- Registerkommunikation
              D.SHIFTREG(7 downto 5) <= SLAVEID;
              D.SHIFTREG(4 downto 0) <= (others => '-');
            else --(MSEL='0') Befehl
              D.SHIFTREG <= DOUTR;
            end if;
            D.CRCREG <= crcrek(Q.CRCREG, Q.SHIFTREG(Q.SHIFTREG'high),
                                                                 CrcPolyReg, 4);
          elsif (Q.BITCOUNT<=16) then
            if (Q.BITCOUNT>=11 and Q.BITCOUNT<=14) then
              MAREG <= not(Q.CRCREG(Q.CRCREG'high));
            end if;
            if (Q.BITCOUNT=3 and MSEL='1') then
              D.SHIFTREG <= REGADR & not(WNR);
            elsif (Q.BITCOUNT=8 and MSEL='0') then
              D.SHIFTREG(7 downto 6) <= SLAVEID(2 downto 1);
              D.SHIFTREG(5 downto 0) <= (others => '-');
            elsif (Q.BITCOUNT=15 and MSEL='0') then
              MAREG <= '1';
              D.SHIFTREG <= DOUTR;
            elsif (Q.BITCOUNT<11 or Q.BITCOUNT>=16) then
              D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
            end if;
            if (Q.BITCOUNT<11) then
              D.CRCREG <= crcrek(Q.CRCREG, Q.SHIFTREG(Q.SHIFTREG'high),
                                                                 CrcPolyReg, 4);
            else
              D.CRCREG <= Q.CRCREG(Q.CRCREG'high-1 downto 0) & '0';
            end if;
            -- Test SlaveID-Vergabe ?
            if (Q.BITCOUNT=16) then
              if (MSEL='1') then -- Registerkommunikation
                if (REGSEL/=not(WNR) and DISCHECK='0') then
                  MAREG <= '0';
                  D.BITCOUNT <= 0;
                  D.NREGERR <= '0';
                  D.MBZ101STATE <= sEnd;
                else
                  MAREG <= WNR;
                end if;
              else --(MSEL='0') Befehl
                if (SLAVEID(0)='0') then -- ohne Acknowledge-Test
                  MAREG <= '1'; --Ausfuehrungsbestaetigung
                  D.BITCOUNT <= 0;
                  D.MBZ101STATE <= sEnd;
                else -- (SLAVEID(0)='1') mit Acknowledge-Test
                  MAREG <= '0';
                  if (REGSEL/=Q.SHIFTREG(Q.SHIFTREG'high)) then
                    D.BITCOUNT <= 0;
                    D.NREGERR <= '0';
                    D.MBZ101STATE <= sEnd;
                  end if;
                end if;
              end if;
            end if;

          else                                                 -- (BITCOUNT>=17)
            MAREG <= '0';
            D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
            if (MSEL='1') then -- Registerkommunikation
              if (REGSEL/=WNR and DISCHECK='0') then            -- kein ADRVALID
                D.BITCOUNT <= 0;
                D.NREGERR <= '0';
                D.NDELAYERR <= '0';
                D.MBZ101STATE <= sEnd;
              else
                if (WNR='1') then                                    -- WriteReg
                  D.SHIFTREG <= DOUTR;                   -- assemble first value
                  MAREG <= '1';
                  D.CRCREG <= (others => '0');
                  D.BITCOUNT <= 1;
                  D.MBZ101STATE <= sWriteRegC;                        -- ReadReg
                else
                  MAREG <= '1'; --Startbit
                  D.SHIFTREG <= (others => '-');
                  D.CRCREG <= (others => '-');
                  D.BITCOUNT <= 0;
                  D.MBZ101STATE <= sReadRegC;                         -- ReadReg
                end if;
              end if;
            else --(MSEL='0') Befehl
              if (REGSEL/=Q.SHIFTREG(Q.SHIFTREG'high)) then
                D.BITCOUNT <= 0;
                D.NREGERR <= '0';
                D.MBZ101STATE <= sEnd;
              elsif (Q.BITCOUNT=23) then
                MAREG <= '1'; --Ausfuehrungsbestaetigung
                D.BITCOUNT <= 0;
                D.MBZ101STATE <= sEnd;
              end if;
            end if;
          end if;
        end if;

      when sWriteRegC =>
        if (vNEXTBITAB) then
          if (Q.BITCOUNT=1) then
            if (Q.BUSYCOUNT<tBusyCount'high) then    -- increment timeoutcounter
              D.BUSYCOUNT <= Q.BUSYCOUNT + 1;
            end if;
          end if;
        end if;
        if (NEXTBITC='1') then
          D.BITCOUNT <= Q.BITCOUNT + 1;
          MAREG <= Q.SHIFTREG(Q.SHIFTREG'high);
          if (Q.BITCOUNT=0) then                                     -- startbit
            D.SHIFTREG <= DOUTR;                          -- assemble next value
            MAREG <= '1';
            D.SEND <= '-';
            D.CRCREG <= (others => '0');
            if (REGSEL/='0' and DISCHECK='0') then            -- no ACK/STOP-bit
              MAREG <= '0';
              D.BITCOUNT <= 0;
              D.NREGERR <= '0';
              D.NDELAYERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          elsif (Q.BITCOUNT=1) then                            -- MeasureBusyReg
            if (REGSEL='1' or DISCHECK='1') then
              D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
              D.SEND <= Q.SHIFTREG(Q.SHIFTREG'high);
              D.CRCREG <= crcrek(Q.CRCREG, Q.SHIFTREG(Q.SHIFTREG'high),
                                                                 CrcPolyReg, 4);
              D.BUSYCOUNT <= 0;
            else
              MAREG <= '1';
              D.BITCOUNT <= Q.BITCOUNT;                         -- wait on start
              if (Q.BUSYCOUNT<tBusyCount'high) then      -- incr. timeoutcounter
                null;
              else                                                    -- timeout
                MAREG <= '0';
                D.BITCOUNT <= 0;
                D.BUSYCOUNT <= 0;
                D.NDELAYERR <= '0';
                D.NREGERR <= '0';
                D.MBZ101STATE <= sEnd;
              end if;
            end if;
          elsif (Q.BITCOUNT=13) then
            D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
            D.SEND <= Q.SHIFTREG(Q.SHIFTREG'high);
            D.CRCREG <= (others => '-');
            if (REGSEL=Q.SEND or DISCHECK='1') then       -- check backsent data
              if (Q.REGCOUNT=REGNUM) then
              else
                D.BITCOUNT <= 0;
                D.REGCOUNT <= unsigned(Q.REGCOUNT) +
                                             conv_unsigned(1,Q.REGCOUNT'length);
              end if;
            else                                          -- backsent data wrong
              MAREG <= '0';
              D.BITCOUNT <= 0;
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          elsif (Q.BITCOUNT=14) then      -- End of transfer (Send not(Start)=0)
            MAREG <= '0';
            D.SHIFTREG <= (others => '-');
            D.SEND <= '-';
            D.CRCREG <= (others => '-');
            D.REGCOUNT <= (others => '0');      -- all bytes correct transmitted
          elsif (Q.BITCOUNT=15) then                 -- End of transfer (Send 0)
            MAREG <= '0';
            D.SHIFTREG <= (others => '-');
            D.SEND <= '-';
            D.CRCREG <= (others => '-');
            D.BITCOUNT <= 0;
            D.REGCOUNT <= (others => '0');
            D.MBZ101STATE <= sEnd;
          else                                                  -- (BITCOUNT<13)
            if (REGSEL=Q.SEND or DISCHECK='1') then       -- check backsent data
              D.BITCOUNT <= Q.BITCOUNT + 1;
              D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & '0';
              if (Q.BITCOUNT<9) then
                D.SEND <= Q.SHIFTREG(Q.SHIFTREG'high);
                D.CRCREG <= crcrek(Q.CRCREG, Q.SHIFTREG(Q.SHIFTREG'high),
                                                                 CrcPolyReg, 4);
              else
                MAREG <= not(Q.CRCREG(Q.CRCREG'high));
                D.SEND <= not(Q.CRCREG(Q.CRCREG'high));
                D.CRCREG <= Q.CRCREG(Q.CRCREG'high-1 downto 0) & '0';
              end if;
            else                                          -- backsent data wrong
              MAREG <= '0';
              D.BITCOUNT <= 0;
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          end if;
        end if;

      when sReadRegC =>
        if (Q.BITCOUNT=9 and NEXTBITC='1') then
          WRR <= '1';
        end if;
        if (vNEXTBITAB) then
          if (Q.BITCOUNT=0) then
            if (Q.BUSYCOUNT<tBusyCount'high) then    -- increment timeoutcounter
              D.BUSYCOUNT <= Q.BUSYCOUNT + 1;
            end if;
          end if;
        end if;
        if (NEXTBITC='1') then
          D.BITCOUNT <= Q.BITCOUNT + 1;
          D.SEND <= '-';
          MAREG <= '0';
          if (Q.BITCOUNT=0) then
            D.SHIFTREG <= (Others => '-');
            D.CRCREG <= (others => '0');
            if (REGSEL='1') then                         -- correct slave-answer
              D.BUSYCOUNT <= 0;
            else
              MAREG <= '1'; --Startbit
              D.BITCOUNT <= Q.BITCOUNT;
              if (Q.BUSYCOUNT<tBusyCount'high) then       -- no start from slave
                null;
              else                                       -- not existing address
                D.BITCOUNT <= 0;
                D.BUSYCOUNT <= 0;
                D.NDELAYERR <= '0';
                D.NREGERR <= '0';
                D.MBZ101STATE <= sEnd;
              end if;
            end if;
          elsif (Q.BITCOUNT<=8) then                                 -- databits
            D.SHIFTREG <= Q.SHIFTREG(Q.SHIFTREG'high-1 downto 0) & REGSEL;
            D.CRCREG <= crcrek(Q.CRCREG, REGSEL, CrcPolyReg, 4);
          elsif (Q.BITCOUNT=13) then
            D.SHIFTREG <= (Others => '-');
            D.CRCREG <= (others => '0');
            if (crcok(Q.CRCREG)) then                               -- check CRC
              if (Q.REGCOUNT=REGNUM) then
                D.BITCOUNT <= 0;
                D.REGCOUNT <= (others => '0');  -- all bytes correct transmitted
                D.MBZ101STATE <= sEnd;
              else
                D.REGCOUNT <= unsigned(Q.REGCOUNT) +           -- read next byte
                                             conv_unsigned(1,Q.REGCOUNT'length);
                if (REGSEL='0') then      -- check STOP-Bit (next Address valid)
                  MAREG <= '1';                                       --Startbit
                  D.BITCOUNT <= 0;
                else
                  D.BITCOUNT <= 0;
                  D.NREGERR <= '0';
                  D.NDELAYERR <= '0';
                  D.MBZ101STATE <= sEnd;
                end if;
              end if;
            else
              D.BITCOUNT <= 0;
              D.NREGERR <= '0';
              D.MBZ101STATE <= sEnd;
            end if;
          else                                           -- BITCOUNT<13 CRC-bits
            D.SHIFTREG <= (Others => '-');
            D.CRCREG <= crcrek(Q.CRCREG, not(REGSEL), CrcPolyReg, 4);
          end if;
        end if;

    end case;
  end if;
end process;

S101: ADRR <= Q.REGCOUNT;
S102: DINR <= Q.SHIFTREG(7 downto 0);
S104: NDELAYERR <= Q.NDELAYERR;
S105: NREGERR <= Q.NREGERR;
S106: REGEND <= '1' when (Q.MBZ101STATE=sEnd) else
                '0';
S107: D_REGEND <= '1' when (D.MBZ101STATE=sEnd and Q.MBZ101STATE/=sEnd) else
                  '0';
S108: REGBYTES <= Q.REGCOUNT;
S109: PROCREG <= '1' when (Q.MBZ101STATE/=sReset and Q.MBZ101STATE/=sEnd) else
                 '0';
end syn;
