-- We added the serial data output first_slave_data.
--
--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB2
-- Title     : FSM Sens
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz : Erste Version
-- X  Sz : komplett ueberarbeitet
-- X  Sz : CRC erweitert auf 16 Bit mit Startwert
-- X  Sz : Ueberlauf bei MeasureDelay ueber COKS melden
-- X  Sz : FINISH von ENDS und MB2STATEA abhaengig
-- X  Sz 150804 : Test auf freien Speicher fuer CRC von RamWidth abhaengig.
-- X  Sz 150804 : CRC Schreiben fuer RamWidth=16 und 32 korrigiert.
-- -----------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity mb2 is
  generic(
    RamWidth         : integer := 8;
    SlavesPerChannel : integer := 1;
    CrcRegLength     : integer := 16;
    UseCrcStartvalue : integer := 1
  );
  port (
    NRES : in std_logic;                                    -- Reset (low aktiv)
    CLK  : in std_logic;                                                 -- Takt
    -- Frame-Control -----------------------------------------------------------
    INIT    : in std_logic;
    PHASE   : in std_logic;
    RECEIVE : in std_logic;                                  -- Receiving active
    SEND    : in std_logic;                                    -- Sending active
    VALIDS  : out std_logic_vector(1 to SlavesPerChannel);
    ENDSALL : out std_logic;                               -- Sensordaten fertig
    FINISH  : out std_logic;                               -- MB2STATE = sFinish
    ENDSI   : in  std_logic;                 -- SensorDaten beendet (Vorgaenger)
    ENDSO   : out std_logic;                               -- Sensordaten fertig
    ENDAI   : in  std_logic;
    ENDAO   : out std_logic;                               -- Sensordaten fertig
    COKSI   : in  std_logic;            -- CRC-Check SensorDaten OK (Vorgaenger)
    COKSO   : out std_logic;                         -- CRC-Check SensorDaten OK
    ENCLKS  : in std_logic;
    ENCLKA  : in std_logic;
    -- Channels-Select ---------------------------------------------------------
    CDS      : out std_logic;                                -- RegisterDatenbit
    MOS      : out std_logic;
    RECCDS   : out std_logic;                                   -- CDS empfangen
    SLSAMPLE : in  std_logic_vector(3 downto 0);               -- Output 2.latch
    SLSSI    : in  std_logic;                                  -- Sample for SSI
    -- Ram-Access --------------------------------------------------------------
    DINS     : out std_logic_vector(RamWidth-1 downto 0);          -- Sensordata
    DOUTS    : in  std_logic_vector(RamWidth-1 downto 0);        -- Actuatordata
    WRS      : out std_logic;                            -- Speicher beschreiben
    ADRS     : out std_logic_vector(5 downto 0);     -- Bitauswahl Datenspeicher
    -- Config ------------------------------------------------------------------
    SLAVELOC : in  std_logic;                         -- 1: Slave ist Firstslave
    ACTnSENS : in  std_logic_vector(1 to SlavesPerChannel);
    BISSMOD  : in  std_logic;                             -- BiSS-Model 0=B, 1=C
    SELSSI   : in  std_logic;                  -- Select SSI-Modus 0=BiSS, 1=SSI
    NOCRC    : in  std_logic;                  -- CRC not stored in process data
    CFG      : in  std_logic_vector(SlavesPerChannel*32-1 downto 0);   -- Config
    -- Not in the original IP --------------------------------------------------
    -- Data from the first slave.  It does not include the CRC.  It is shifted
    -- down by 2 bits to exclude the error and warning bits.
    first_slave_data       : out std_logic_vector(31 downto 0);
    -- This signal is high for 1 clock every time the CRC check passes.
    first_slave_data_valid : out std_logic
  );
-- synopsys translate_off
begin
  assert (RamWidth = 8 or RamWidth = 16 or RamWidth = 32)
    report "RamWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
    -- synopsys translate_on
end mb2;
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_arith.all;
library mb;
use mb.mb.crcrek;
use mb.mb.ccrc3;
use mb.mb.ccrc4;
use mb.mb.ccrc5;
use mb.mb.ccrc6;
use mb.mb.ccrc7;
use mb.mb.ccrc8;
use mb.mb.ccrc16;
architecture syn of mb2 is
  type tMB2StateS is (sIdle,                                              -- 000
                      sTestSL,                                            -- 001
                      sMeasureDelay,                                      -- 010
                      sWaitForStart,                                      -- 011
                      sCDS,                                               -- 100
                      sData,                                              -- 101
                      sCrc,                                               -- 110
                      sFinish);                                           -- 111
  type tMB2StateA is (sIdle,                                              -- 000
                      sCDS,                                               -- 001
                      sCompensateDelay,                                   -- 010
                      sLeadingStop,                                       -- 011
                      sData,                                              -- 100
                      sCrc,                                               -- 101
                      sPreFinish,                                         -- 110
                      sFinish);                                           -- 111
  subtype tBitCount is std_logic_vector(5 downto 0);
  subtype tSlaveCnt is integer range 0 to SlavesPerChannel-1;
  subtype tDelayCnt is std_logic_vector(5 downto 0);
  type tStorage is record
    MB2STATES : tMB2StateS;
    DELAYCNT  : tDelayCnt;                                      -- Delay-Counter
    SELSL     : std_logic_vector(1 downto 0);
    -- Controldata -------------------------------------------------------------
    CDS : std_logic;
    -- Sensordata --------------------------------------------------------------
    BITCOUNTS : tBitCount;
    SLAVECNTS : tSlaveCnt;
    -- Changed to 32 bits from 31 bits for the first_slave_data output.
    SHIFTREGS : std_logic_vector(31 downto 0);
    CRCREGS   : std_logic_vector(CrcRegLength-1 downto 0);       -- CRC-Register
    VALIDS    : std_logic_vector(1 to SlavesPerChannel);
    COKS      : std_logic;
    G2BS      : std_logic;              -- register for gray-to-binary converter
    -- Actuatordata
    MB2STATEA : tMB2StateA;
    BITCOUNTA : tBitCount;
    SLAVECNTA : tSlaveCnt;
    SHIFTREGA : std_logic_vector(RamWidth-2 downto 0);
    CRCREGA   : std_logic_vector(CrcRegLength-1 downto 0);       -- CRC-Register
    FIRSTBA   : std_logic;
  end record;
  ------------------------------------------------------------------------------
  signal Q, D        : tStorage;
  signal D_DELAYCNTA : tDelayCnt;
  signal ENDS        : std_logic;                          -- Sensordaten fertig
  signal ENDA        : std_logic;
  signal SL          : std_logic;                                  -- Selcted SL
  ------------------------------------------------------------------------------
  function fNextSlaveCnt (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    ACTnSENS  : std_logic;
    cSlaveCnt : tSlaveCnt
  ) return tSlaveCnt is
  begin
   for vSlaveCnt in 1 to tSlaveCnt'high loop
     if (vSlaveCnt > cSlaveCnt) then
        if (   CFG(vSlaveCnt*32 + 6) = '1'                              -- ENSCD
           or (ACTnSENS = '1' and CFG(vSlaveCnt*32 + 7) = '1')) then    -- STOPA
         return vSlaveCnt;
        end if;
      end if;
    end loop;
    return 0;
  end function fNextSlaveCnt;
  ------------------------------------------------------------------------------
  function fDLEN (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return std_logic_vector is
    variable vDLEN : std_logic_vector(5 downto 0);
  begin
    for i in vDLEN'range loop
      vDLEN(i) := CFG(cSlaveCnt*32 + i);
    end loop;
    return vDLEN;
  end function fDLEN;
  ------------------------------------------------------------------------------
  function fENSLAVE (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return std_logic is
  begin
    return CFG(cSlaveCnt*32 + 6);
  end function fENSLAVE;
  ------------------------------------------------------------------------------
  function fGRAY (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return std_logic is
  begin
    return CFG(cSlaveCnt*32 + 7);
  end function fGRAY;
  ------------------------------------------------------------------------------
  function fLSTOP (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return std_logic is
  begin
    return CFG(cSlaveCnt*32 + 7);
  end function fLSTOP;
  ------------------------------------------------------------------------------
  function fCRCPOLY (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return std_logic_vector is
    variable vTMP : std_logic_vector(7 downto 0);
    variable vCRCPOLY : std_logic_vector(CrcRegLength-1 downto 0);
    variable vCRCLEN : natural range 0 to 31;
  begin
    for i in vTMP'range loop
      vTMP(i) := CFG(cSlaveCnt*32 + 8 + i);
    end loop;
    vCRCPOLY := (others => '0');
    if (CFG(cSlaveCnt*32 + 15)='0') then
      vCRCLEN := conv_integer(unsigned(vTMP(4 downto 0)));
      case vCRCLEN is
        when  3 => vCRCPOLY(2 downto 0)  := cCrc3(3 downto 1);
        when  4 => vCRCPOLY(3 downto 0)  := cCrc4(4 downto 1);
        when  5 => vCRCPOLY(4 downto 0)  := cCrc5(5 downto 1);
        when  6 => vCRCPOLY(5 downto 0)  := cCrc6(6 downto 1);
        when  7 => vCRCPOLY(6 downto 0)  := cCrc7(7 downto 1);
        when  8 => vCRCPOLY(7 downto 0)  := cCrc8(8 downto 1);
        when 16 => vCRCPOLY(15 downto 0) := cCrc16(16 downto 1);
        when others => null;
      end case;
    else
      for i in vCRCPOLY'range loop
        vCRCPOLY(i) := CFG(cSlaveCnt*32 + 8 + i);
      end loop;
    end if;
    return vCRCPOLY;
  end function fCRCPOLY;
  ------------------------------------------------------------------------------
  function fINVCRC (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return std_logic is
  begin
--    return CFG(cSlaveCnt*32 + 15);
    return '1';
  end function fINVCRC;
  ------------------------------------------------------------------------------
  function fCRCLEN (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return integer is
    variable vTMP : std_logic_vector(7 downto 0);
    variable vCRCPOLY : std_logic_vector(6 downto 0);
  begin
    for i in vTMP'range loop
      vTMP(i) := CFG(cSlaveCnt*32 + 8 + i);
    end loop;
    if (CFG(cSlaveCnt*32 + 15)='0') then
      return conv_integer(unsigned(vTMP(4 downto 0)));
    else
      if (vTMP(6) = '1') then
        return 7;
      elsif (vTMP(5) = '1') then
        return 6;
      elsif (vTMP(4) = '1') then
        return 5;
      elsif (vTMP(3) = '1') then
        return 4;
      elsif (vTMP(2) = '1') then
        return 3;
      elsif (vTMP(1) = '1') then
        return 2;
      elsif (vTMP(0) = '1') then
        return 1;
      else
        return 0;
      end if;
    end if;
  end function fCRCLEN;
--------------------------------------------------------------------------------
  function fCRCSTART (
    CFG       : std_logic_vector(SlavesPerChannel*32-1 downto 0);
    cSlaveCnt : tSlaveCnt
  ) return std_logic_vector is
    variable vCRCSTART : std_logic_vector(CrcRegLength-1 downto 0);
  begin
    if (UseCrcStartValue=0) then
      vCRCSTART := (others => '0');
    else
      for i in vCRCSTART'range loop
        vCRCSTART(i) := CFG(cSlaveCnt*32 + 16 + i);
      end loop;
    end if;
    return vCRCSTART;
  end function fCRCSTART;
  ------------------------------------------------------------------------------
begin
  ------------------------------------------------------------------------------
  lSL : SL <= SLSAMPLE(conv_integer(unsigned(Q.SELSL))) when SELSSI='0' else
              SLSSI;
  ------------------------------------------------------------------------------
  lQ: process(NRES, CLK)                                                    -- Q
  begin
    if (NRES = '0') then
      Q.DELAYCNT  <= (others => '0');
      Q.MB2STATES <= sIdle;
      Q.SELSL     <= (others => '0');
      Q.CDS       <= '0';
      Q.BITCOUNTS <= (others => '0');
      Q.SLAVECNTS <= 0;
      Q.SHIFTREGS <= (others => '0');
      Q.CRCREGS   <= (others => '0');
      Q.VALIDS    <= (others => '0');
      Q.COKS      <= '0';
      Q.G2BS      <= '0';
      Q.MB2STATEA <= sIdle;
      Q.BITCOUNTA <= (others => '0');
      Q.SLAVECNTA <= 0;
      Q.SHIFTREGA <= (others => '0');
      Q.CRCREGA   <= (others => '0');
      Q.FIRSTBA   <= '0';
    elsif (rising_edge(CLK)) then
      if (ENCLKS = '1') then
        Q.DELAYCNT  <= D.DELAYCNT;
        Q.MB2STATES <= D.MB2STATES;
        Q.SELSL     <= D.SELSL;
        Q.CDS       <= D.CDS;
        Q.BITCOUNTS <= D.BITCOUNTS;
        Q.SLAVECNTS <= D.SLAVECNTS;
        Q.SHIFTREGS <= D.SHIFTREGS;
        Q.CRCREGS   <= D.CRCREGS;
        Q.VALIDS    <= D.VALIDS;
        Q.COKS      <= D.COKS;
        Q.G2BS      <= D.G2BS;
      end if;
      if (ENCLKA = '1') then
        Q.DELAYCNT  <= D_DELAYCNTA;
        Q.MB2STATEA <= D.MB2STATEA;
        Q.BITCOUNTA <= D.BITCOUNTA;
        Q.SLAVECNTA <= D.SLAVECNTA;
        Q.SHIFTREGA <= D.SHIFTREGA;
        Q.CRCREGA   <= D.CRCREGA;
        Q.FIRSTBA   <= D.FIRSTBA;
      end if;
    end if;
  end process;

  lD: process(Q, RECEIVE, SL, SLSAMPLE, SLAVELOC, BISSMOD, INIT, SELSSI,
              ENDSI, ENDS, ENCLKS, SEND, ENDAI, DOUTS, CFG, ACTnSENS, NOCRC)
    variable vCRCREGS : std_logic_vector(Q.CRCREGS'range);
    variable vMOS     : std_logic;
  begin
    D           <= Q;
    D_DELAYCNTA <= Q.DELAYCNT;
    vCRCREGS    := (others => 'X');
    vMOS        := 'X';
    WRS         <= '0';
    ENDS        <= '0';
    MOS         <= '0';
    ENDA        <= '0';
    RECCDS      <= '0';
    -- Sensodata ---------------------------------------------------------------
    if (RECEIVE = '0') then
      D.MB2STATES <= sIdle;
      D.DELAYCNT  <= (others => '0');
      D.SELSL     <= "00";
      D.CDS       <= '0';
      D.BITCOUNTS <= fDLEN(CFG, Q.SLAVECNTS);
      D.SLAVECNTS <= 0;
      D.SHIFTREGS <= (others => '0');
      D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
      D.VALIDS    <= (others => '0');
      D.COKS      <= '1';
      D.G2BS      <= '0';
    else
      case Q.MB2STATES is
        when sIdle =>
          D.DELAYCNT  <= (others => '0');
          D.SELSL     <= "00";
          D.CDS       <= '0';
          D.BITCOUNTS <= fDLEN(CFG, Q.SLAVECNTS);
          D.SLAVECNTS <= 0;
          D.SHIFTREGS <= (others => '0');
          D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
          D.VALIDS    <= (others => '0');
          D.COKS      <= '1';
          D.G2BS      <= '0';
          if (RECEIVE = '1') then
            if (SELSSI = '1') then
              if (SLAVELOC = '1') then
                D.MB2STATES <= sData;
              else
                D.MB2STATES <= sWaitForStart;
              end if;
            else
              D.MB2STATES <= sTestSL;
            end if;
          end if;
        when sTestSL =>
          D.DELAYCNT <= (others => '0');
          D.SELSL     <= "00";
          D.CDS       <= '0';
          D.BITCOUNTS <= fDLEN(CFG, Q.SLAVECNTS);
          D.SLAVECNTS <= 0;
          D.SHIFTREGS <= (others => '0');
          D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
          D.VALIDS    <= (others => '0');
          D.COKS      <= '1';
          D.G2BS      <= '0';
          if (SLSAMPLE = "1111") then
            D.MB2STATES <= sMeasureDelay;
          else
            D.MB2STATES <= sMeasureDelay;
            --D.MB2STATES <= sFinish; -- unsicher
          end if;
        when sMeasureDelay =>
          D.SELSL     <= "00";
          D.CDS       <= '0';
          D.BITCOUNTS <= fDLEN(CFG, Q.SLAVECNTS);
          D.SLAVECNTS <= 0;
          D.SHIFTREGS <= (others => '0');
          D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
          D.VALIDS    <= (others => '0');
          D.COKS      <= '1';
          D.G2BS      <= '0';
          if (SLSAMPLE = "1111") then
            D.DELAYCNT <= unsigned(Q.DELAYCNT) + 1;
            if (INIT='1' and unsigned(Q.DELAYCNT)=2**Q.DELAYCNT'length-1) then
              if (ENCLKS='1') then
                D.MB2STATES <= sFinish;
                D.COKS      <= '0';
                ENDS        <= '1';
                WRS         <= '1';
              end if;
            end if;
          else
            if (SLSAMPLE(3) = '0') then
              D.SELSL <= "00";
            elsif (SLSAMPLE(0) = '0') then
              D.SELSL <= "01";
            elsif (SLSAMPLE(1) = '0') then
              D.SELSL <= "10";
            else
              D.SELSL <= "11";
              D.DELAYCNT <= unsigned(Q.DELAYCNT) + 1;
            end if;
            if (INIT='1') then
              if (ENCLKS='1') then
                D.MB2STATES <= sFinish;
                ENDS        <= '1';
                WRS         <= '1';
              end if;
            else
              D.MB2STATES <= sWaitForStart;
            end if;
          end if;
        when sWaitForStart =>
          D.CDS       <= '0';
          D.BITCOUNTS <= fDLEN(CFG, Q.SLAVECNTS);
          D.SLAVECNTS <= 0;
          D.SHIFTREGS <= (others => '0');
          D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
          D.VALIDS    <= (others => '0');
          D.COKS      <= '1';
          D.G2BS      <= '0';
          if (SLAVELOC = '1') then
            if (SL = '1') then
              if (BISSMOD = '1') then
                D.MB2STATES <= sCds;
              elsif (fENSLAVE(CFG, Q.SLAVECNTS) = '1') then
                D.MB2STATES <= sData;
              elsif (fNextSlaveCnt(CFG, '0', Q.SLAVECNTS) > 0) then
                D.BITCOUNTS <= fDLEN(CFG, fNextSlaveCnt(CFG, '0', Q.SLAVECNTS));
                D.SLAVECNTS <= fNextSlaveCnt(CFG, '0', Q.SLAVECNTS);
                D.MB2STATES <= sData;
              else
                D.MB2STATES <= sFinish;
                ENDS        <= '1';
              end if;
            end if;
          elsif (ENDSI = '1') then
            if (fENSLAVE(CFG, Q.SLAVECNTS) = '1') then
              D.MB2STATES <= sData;
            elsif (fNextSlaveCnt(CFG, '0', Q.SLAVECNTS) > 0) then
              D.BITCOUNTS <= fDLEN(CFG, fNextSlaveCnt(CFG, '0', Q.SLAVECNTS));
              D.SLAVECNTS <= fNextSlaveCnt(CFG, '0', Q.SLAVECNTS);
              D.MB2STATES <= sData;
            else
              D.MB2STATES <= sFinish;
              ENDS        <= '1';
            end if;
          end if;
        when sCds =>
          D.CDS       <= SL;
          D.BITCOUNTS <= fDLEN(CFG, Q.SLAVECNTS);
          D.SLAVECNTS <= 0;
          D.SHIFTREGS <= (others => '0');
          D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
          D.VALIDS    <= (others => '0');
          D.COKS      <= '1';
          D.G2BS      <= '0';
          RECCDS      <= '1';
          if (fENSLAVE(CFG, Q.SLAVECNTS) = '1') then
            D.MB2STATES <= sData;
          elsif (fNextSlaveCnt(CFG, '0', Q.SLAVECNTS) > 0) then
            D.BITCOUNTS <= fDLEN(CFG, fNextSlaveCnt(CFG, '0', Q.SLAVECNTS));
            D.SLAVECNTS <= fNextSlaveCnt(CFG, '0', Q.SLAVECNTS);
            D.MB2STATES <= sData;
          else
            D.MB2STATES <= sFinish;
            ENDS        <= '1';
          end if;
        when sData     =>
          D.BITCOUNTS <= unsigned(Q.BITCOUNTS) - 1;
          D.SHIFTREGS <= Q.SHIFTREGS(Q.SHIFTREGS'high-1 downto 0) &
                         (SL xor Q.G2BS);
          D.CRCREGS   <= crcrek(
            CRCREG     => Q.CRCREGS,
            SIN        => SL,
            CRCPOLY    => fCRCPOLY(CFG, Q.SLAVECNTS) & '1',
            CRCLEN     => fCRCLEN(CFG, Q.SLAVECNTS)
          );
          RECCDS      <= '1';
          if (SELSSI = '1' and fGRAY(CFG, Q.SLAVECNTS) = '1') then
            D.G2BS <= SL xor Q.G2BS;
          else
            D.G2BS <= '0';
          end if;
          if (   (RamWidth =  8 and Q.BITCOUNTS(2 downto 0) = "000")
              or (RamWidth = 16 and Q.BITCOUNTS(3 downto 0) = "0000")
              or (RamWidth = 32 and Q.BITCOUNTS(4 downto 0) = "00000")) then
            D.SHIFTREGS <= (others => '0');
            WRS <= ENCLKS;
          end if;
          if (unsigned(Q.BITCOUNTS) = 0) then
            D.SHIFTREGS <= (others => '0');
            D.G2BS      <= '0';
            if (conv_integer(unsigned(fCRCPOLY(CFG, Q.SLAVECNTS))) > 0) then
              D.MB2STATES <= sCrc;
              D.BITCOUNTS <=
                std_logic_vector(conv_unsigned(fCRCLEN(CFG, Q.SLAVECNTS)-1, 6));
            else
              D.VALIDS(Q.SLAVECNTS+1) <= '1';
              D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
              if (fNextSlaveCnt(CFG, '0', Q.SLAVECNTS) > 0) then
                D.BITCOUNTS <= fDLEN(CFG, fNextSlaveCnt(CFG, '0', Q.SLAVECNTS));
                D.SLAVECNTS <= fNextSlaveCnt(CFG, '0', Q.SLAVECNTS);
                D.MB2STATES <= sData;
              else
                D.MB2STATES <= sFinish;
                ENDS        <= '1';
              end if;
            end if;
          end if;
        when sCrc  =>
          D.BITCOUNTS <= unsigned(Q.BITCOUNTS) - 1;
          D.SHIFTREGS <= Q.SHIFTREGS(Q.SHIFTREGS'high-1 downto 0) &
                         (SL xor fINVCRC(CFG, Q.SLAVECNTS));
          vCRCREGS := crcrek(
            CRCREG     => Q.CRCREGS,
            SIN        => SL xor fINVCRC(CFG, Q.SLAVECNTS),
            CRCPOLY    => fCRCPOLY(CFG, Q.SLAVECNTS) & '1',
            CRCLEN     => fCRCLEN(CFG, Q.SLAVECNTS)
          );
          D.CRCREGS <= vCRCREGS;
          D.G2BS    <= '0';
          RECCDS      <= '1';
          if (   (RamWidth =  8 and Q.BITCOUNTS(2 downto 0) = "000")
              or (RamWidth = 16 and Q.BITCOUNTS(3 downto 0) = "0000")
              or (RamWidth = 32 and Q.BITCOUNTS(4 downto 0) = "00000")) then
            D.SHIFTREGS <= (others => '0');
            if (    NOCRC='0'
                and fDLEN(CFG, Q.SLAVECNTS)(5 downto 3)/="111"
                and (   fCRCLEN(CFG, Q.SLAVECNTS)<16
                     or fDLEN(CFG, Q.SLAVECNTS)(5 downto 4)/="11")
                and (   RamWidth<16
                     or fDLEN(CFG, Q.SLAVECNTS)(5 downto 4)/="11")
                and (   RamWidth<32
                     or fDLEN(CFG, Q.SLAVECNTS)(5 downto 5)/="1")) then
              WRS <= ENCLKS;
            end if;
          end if;
          if (unsigned(Q.BITCOUNTS) = 0) then
            D.SHIFTREGS <= (others => '0');
            if (unsigned(vCRCREGS) = 0) then
              D.VALIDS(Q.SLAVECNTS+1) <= '1';
            else
              D.COKS <= '0';
            end if;
            if (fNextSlaveCnt(CFG, '0', Q.SLAVECNTS) > 0) then
              D.BITCOUNTS <= fDLEN(CFG, fNextSlaveCnt(CFG, '0', Q.SLAVECNTS));
              D.SLAVECNTS <= fNextSlaveCnt(CFG, '0', Q.SLAVECNTS);
              D.CRCREGS   <=
                           fCRCSTART(CFG, fNextSlaveCnt(CFG, '0', Q.SLAVECNTS));
              D.MB2STATES <= sData;
            else
              D.MB2STATES <= sFinish;
              ENDS        <= '1';
            end if;
          end if;
        when sFinish =>
          D.BITCOUNTS <= fDLEN(CFG, Q.SLAVECNTS);
          D.SLAVECNTS <= 0;
          D.SHIFTREGS <= (others => '0');
          D.CRCREGS   <= fCRCSTART(CFG, Q.SLAVECNTS);
          D.G2BS      <= '0';
          ENDS        <= '1';
          RECCDS      <= '1';
      end case;
    end if;
    -- Actuartordata -----------------------------------------------------------
    if (SEND = '0') then
      D.MB2STATEA <= sIdle;
      D.SLAVECNTA <= 0;
      D.BITCOUNTA <= fDLEN(CFG, Q.SLAVECNTA);
      D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
      D.CRCREGA   <= fCRCSTART(CFG, Q.SLAVECNTA);
      D.FIRSTBA   <= '1';
    else
      case Q.MB2STATEA is
        when sIdle =>
          D.SLAVECNTA <= 0;
          D.BITCOUNTA <= fDLEN(CFG, Q.SLAVECNTA);
          D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
          D.CRCREGA   <= fCRCSTART(CFG, Q.SLAVECNTA);
          D.FIRSTBA   <= '1';
          if (SEND = '1') then
            if (SELSSI = '1') then
              D.MB2STATEA <= sPreFinish;
            elsif (SLAVELOC = '1') then
              if (BISSMOD = '1') then
                D.MB2STATEA <= sCDS;
              else
                D.MB2STATEA <= sCompensateDelay;
              end if;
            elsif (ENDAI = '1') then
              if (fLSTOP(CFG, Q.SLAVECNTA) = '1') then
                D.MB2STATEA <= sLeadingStop;
              elsif (fENSLAVE(CFG, Q.SLAVECNTA) = '1') then
                D.MB2STATEA <= sData;
              elsif (fNextSlaveCnt(CFG, '1', Q.SLAVECNTA) > 0) then
                D.BITCOUNTA <= fDLEN(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA));
                D.SLAVECNTA <= fNextSlaveCnt(CFG, '1', Q.SLAVECNTA);
                if (fLSTOP(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA))='1') then
                  D.MB2STATEA <= sLeadingStop;
                else
                  D.MB2STATEA <= sData;
                end if;
              else
                D.MB2STATEA <= sPreFinish;
                ENDA        <= '1';
              end if;
            end if;
          end if;
        when sCDS =>
          D.BITCOUNTA <= fDLEN(CFG, Q.SLAVECNTA);
          D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
          D.CRCREGA   <= fCRCSTART(CFG, Q.SLAVECNTA);
          D.FIRSTBA   <= '1';
          if (unsigned(Q.DELAYCNT) = 0) then
            if (fLSTOP(CFG, Q.SLAVECNTA) = '1') then
              D.MB2STATEA <= sLeadingStop;
            elsif (fENSLAVE(CFG, Q.SLAVECNTA) = '1') then
              D.MB2STATEA <= sData;
            elsif (fNextSlaveCnt(CFG, '1', Q.SLAVECNTA) > 0) then
              D.BITCOUNTA <= fDLEN(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA));
              D.SLAVECNTA <= fNextSlaveCnt(CFG, '1', Q.SLAVECNTA);
              if (fLSTOP(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA)) = '1') then
                D.MB2STATEA <= sLeadingStop;
              else
                D.MB2STATEA <= sData;
              end if;
            else
              D.MB2STATEA <= sPreFinish;
              ENDA        <= '1';
            end if;
          else
            D.MB2STATEA <= sCompensateDelay;
            D_DELAYCNTA  <= unsigned(Q.DELAYCNT) - 1;
          end if;
        when sCompensateDelay =>
          D.BITCOUNTA <= fDLEN(CFG, Q.SLAVECNTA);
          D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
          D.CRCREGA   <= fCRCSTART(CFG, Q.SLAVECNTA);
          D.FIRSTBA   <= '1';
          if (unsigned(Q.DELAYCNT) = 0) then
            if (fLSTOP(CFG, Q.SLAVECNTA) = '1') then
              D.MB2STATEA <= sLeadingStop;
            elsif (fENSLAVE(CFG, Q.SLAVECNTA) = '1') then
              D.MB2STATEA <= sData;
            elsif (fNextSlaveCnt(CFG, '1', Q.SLAVECNTA) > 0) then
              D.BITCOUNTA <= fDLEN(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA));
              D.SLAVECNTA <= fNextSlaveCnt(CFG, '1', Q.SLAVECNTA);
              if (fLSTOP(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA)) = '1') then
                D.MB2STATEA <= sLeadingStop;
              else
                D.MB2STATEA <= sData;
              end if;
            else
              D.MB2STATEA <= sPreFinish;
              ENDA        <= '1';
            end if;
          else
            D_DELAYCNTA <= unsigned(Q.DELAYCNT) - 1;
          end if;
        when sLeadingStop =>
          D.BITCOUNTA <= fDLEN(CFG, Q.SLAVECNTA);
          D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
          D.CRCREGA   <= fCRCSTART(CFG, Q.SLAVECNTA);
          D.FIRSTBA   <= '1';
          if (fENSLAVE(CFG, Q.SLAVECNTA) = '1') then
            D.MB2STATEA <= sData;
          elsif (fNextSlaveCnt(CFG, '1', Q.SLAVECNTA) > 0) then
            D.BITCOUNTA <= fDLEN(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA));
            D.SLAVECNTA <= fNextSlaveCnt(CFG, '1', Q.SLAVECNTA);
            if (fLSTOP(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA)) = '1') then
              D.MB2STATEA <= sLeadingStop;
            else
              D.MB2STATEA <= sData;
            end if;
          else
            D.MB2STATEA <= sPreFinish;
            ENDA        <= '1';
          end if;
        when sData     =>
          D.BITCOUNTA <= unsigned(Q.BITCOUNTA) - 1;
          D.SHIFTREGA <= Q.SHIFTREGA(Q.SHIFTREGA'high-1 downto 0) & '0';
          if (Q.FIRSTBA = '0' or
              conv_integer(unsigned(fDLEN(CFG, Q.SLAVECNTA))) mod RamWidth = 0
             ) then
            vMOS := Q.SHIFTREGA(Q.SHIFTREGA'high);
          else
            vMOS := Q.SHIFTREGA(conv_integer(unsigned(
                                    fDLEN(CFG, Q.SLAVECNTA))) mod RamWidth - 1);
          end if;
          if (Q.BITCOUNTA = fDLEN(CFG, Q.SLAVECNTA)) then
            D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
            vMOS := DOUTS(conv_integer(unsigned(
                                        fDLEN(CFG, Q.SLAVECNTA))) mod RamWidth);
          end if;
          if (   (RamWidth =  8 and Q.BITCOUNTA(2 downto 0) = "111")
              or (RamWidth = 16 and Q.BITCOUNTA(3 downto 0) = "1111")
              or (RamWidth = 32 and Q.BITCOUNTA(4 downto 0) = "11111")) then
            D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
            vMOS := DOUTS(RamWidth-1);
            D.FIRSTBA   <= '0';
          end if;
          MOS <= vMOS and ACTnSENS(Q.SLAVECNTA+1);
          D.CRCREGA   <= crcrek(
            CRCREG     => Q.CRCREGA,
            SIN        => vMOS,
            CRCPOLY    => fCRCPOLY(CFG, Q.SLAVECNTA) & '1',
            CRCLEN     => fCRCLEN(CFG, Q.SLAVECNTA)
          );
          if (unsigned(Q.BITCOUNTA) = 0) then
            D.SHIFTREGA <= DOUTS(RamWidth-2 downto 0);
            D.FIRSTBA   <= '1';
            if (conv_integer(unsigned(fCRCPOLY(CFG, Q.SLAVECNTA))) > 0) then
              D.MB2STATEA <= sCrc;
              D.BITCOUNTA <=
                std_logic_vector(conv_unsigned(fCRCLEN(CFG, Q.SLAVECNTA)-1, 6));
            else
              if (fNextSlaveCnt(CFG, '1', Q.SLAVECNTA) > 0) then
                D.BITCOUNTA <= fDLEN(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA));
                D.SLAVECNTA <= fNextSlaveCnt(CFG, '1', Q.SLAVECNTA);
                if (fLSTOP(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA))='1') then
                  D.MB2STATEA <= sLeadingStop;
                else
                  D.MB2STATEA <= sData;
                end if;
              else
                D.MB2STATEA <= sPreFinish;
                ENDA        <= '1';
              end if;
            end if;
          end if;
        when sCrc =>
          MOS         <=     (    Q.CRCREGA(fCRCLEN(CFG, Q.SLAVECNTA)-1)
                              xor fINVCRC(CFG, Q.SLAVECNTA))
                         and ACTnSENS(Q.SLAVECNTA+1);
          D.BITCOUNTA <= unsigned(Q.BITCOUNTA) - 1;
          D.SHIFTREGA <= Q.SHIFTREGA(Q.SHIFTREGA'high-1 downto 0) & '0';
          D.CRCREGA   <= Q.CRCREGA(Q.CRCREGA'high-1 downto 0) & '0';
          D.FIRSTBA   <= '1';
          if (unsigned(Q.BITCOUNTA) = 0) then
            if (fNextSlaveCnt(CFG, '1', Q.SLAVECNTA) > 0) then
              D.BITCOUNTA <= fDLEN(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA));
              D.SLAVECNTA <= fNextSlaveCnt(CFG, '1', Q.SLAVECNTA);
              D.CRCREGA   <=
                           fCRCSTART(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA));
              if (fLSTOP(CFG, fNextSlaveCnt(CFG, '1', Q.SLAVECNTA)) = '1') then
                D.MB2STATEA <= sLeadingStop;
              else
                D.MB2STATEA <= sData;
              end if;
            else
              D.MB2STATEA <= sPreFinish;
              ENDA        <= '1';
            end if;
          end if;
        when sPreFinish | sFinish =>
          if (ENDS='1') then
            D.MB2STATEA <= sFinish;           -- Auf die Empfangsmaschine warten
          end if;
          ENDA <= '1';
      end case;
    end if;
  end process;
  ------------------------------------------------------------------------------
  lADRS: process (Q, INIT, PHASE) is
  begin
    if (INIT='1') then
      ADRS <=(others => '0');
    elsif (PHASE='0') then
      if (Q.MB2STATES/=sCrc) then
        ADRS(2 downto 0) <= Q.BITCOUNTS(5 downto 3);
      else
        ADRS(2 downto 0) <= not(Q.BITCOUNTS(5 downto 3));
      end if;
      ADRS(5 downto 3) <= std_logic_vector(conv_unsigned(Q.SLAVECNTS, 3));
    else
      ADRS(2 downto 0) <= Q.BITCOUNTA(5 downto 3);
      ADRS(5 downto 3) <= std_logic_vector(conv_unsigned(Q.SLAVECNTA, 3));
    end if;
  end process lADRS;
  ------------------------------------------------------------------------------
  lDINS: process(Q, CFG, INIT, SL, SLSAMPLE)
  begin
    DINS <= (others => '0');
    if (INIT='1') then
      DINS(7 downto 2) <= Q.DELAYCNT;
      DINS(1 downto 0) <= "11";
      if (SLSAMPLE(3) = '0') then
        DINS(1 downto 0) <= "01";
      elsif (SLSAMPLE(0) = '0') then
        DINS(1 downto 0) <= "10";
      elsif (SLSAMPLE(1) = '0') then
        DINS(1 downto 0) <= "11";
      elsif (SLSAMPLE(2) = '0') then
        DINS(1 downto 0) <= "00";
        DINS(7 downto 2) <= unsigned(Q.DELAYCNT) + 1;
      end if;
    else
      DINS(RamWidth-1 downto 1) <= Q.SHIFTREGS(RamWidth-2 downto 0);
      if (Q.MB2STATES /= sCrc) then
        DINS(0) <= SL xor Q.G2BS;
      else
        if (RamWidth=32) then
          DINS <= (others => '0');
          for i in 7 downto 1 loop             -- DINS(31:25) <= Q.SHIFTREG(6:0)
            DINS(RamWidth-i) <= Q.SHIFTREGS(7-i);
          end loop;
          DINS(RamWidth-8) <= SL xor fINVCRC(CFG, Q.SLAVECNTS);   -- DINS(24) <=
          for i in 7 downto 0 loop            -- DINS(23:16) <= Q.SHIFTREG(14:7)
            DINS(RamWidth/2+i) <= Q.SHIFTREGS(RamWidth+i-25);
          end loop;
        elsif (RamWidth=16) then
          for i in 7 downto 1 loop              -- DINS(15:9) <= Q.SHIFTREG(6:0)
            DINS(RamWidth-i) <= Q.SHIFTREGS(7-i);
          end loop;
          DINS(RamWidth-8) <= SL xor fINVCRC(CFG, Q.SLAVECNTS); -- DINS(8) <= SL
          for i in 7 downto 0 loop              -- DINS(7:0) <= Q.SHIFTREG(14:7)
            DINS(i) <= Q.SHIFTREGS(RamWidth+i-9);
          end loop;
        else
          DINS(0) <= SL xor fINVCRC(CFG, Q.SLAVECNTS);
        end if;
      end if;
    end if;
  end process;
  ------------------------------------------------------------------------------
  lENDSO   : ENDSO   <= ENDS;
  lENDAO   : ENDAO   <= ENDA;
  lENDSALL : ENDSALL <= ENDSI and ENDS;
  lFINISH  : FINISH  <= '1' when (Q.MB2STATEA=sFinish) else '0';
  lCDS     : CDS     <= SL when (Q.MB2STATES=sCDS) else Q.CDS ;
  lCOKSO   : COKSO   <= COKSI and Q.COKS;
  lVALIDS  : VALIDS  <= Q.VALIDS;
  ------------------------------------------------------------------------------

  -- Direct data output.
  save_first_slave_data: process(nres, clk) is
  begin
    if nres = '0' then
      first_slave_data <= (others => '0');
      first_slave_data_valid <= '0';
    elsif rising_edge(clk) then
      first_slave_data_valid <= '0';
      if enclks = '1' then
        if q.mb2states = sdata and q.slavecnts = 0 and d.mb2states = scrc then
          first_slave_data <= q.shiftregs;
        end if;
        if q.mb2states = scrc and q.slavecnts = 0 and d.mb2states = sfinish and
          d.coks = '1' then
          first_slave_data_valid <= '1';
        end if;
      end if;
    end if;
  end process save_first_slave_data;
end syn;
