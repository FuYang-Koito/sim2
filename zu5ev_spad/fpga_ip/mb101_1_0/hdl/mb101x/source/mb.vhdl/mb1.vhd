-- We modified the part that sets `INSTRUCTION(5)` to be compatible with Vivado.
-- That register was the only one with its alias commented out when I got this
-- file.  I did not change the alias.
--
--------------------------------------------------------------------------------
-- iC-Haus (c) 2011
-- Project   : MB
-- Redesign  : X
-- Component : MB1
-- Title     : FSM Main&aREG
--------------------------------------------------------------------------------
-- redesign documentation ------------------------------------------------------
-- -  Sz :  Erste Version
--          P106: Zuweisung von BusWidth abhaengig
--          SENSNREG im Uebergang ReadSens2, Reset auf Null gesetzt
--          crc4 statt crc verwendet
--          EOT geht erst im Uebergang zu ReadSens oder aREG auf Null
--          CDMTIMEOUT bei CDM-Anforderung zurueckgesetzt
--          Zuweisung REGl von BANKSELS abhaengig (nicht BANKSELM)
--          In sWaitTimeOut abfrage von NEXTMA (verhindert kurzen Lo-Puls)
-- - 200704 WDERR wird generiert, wenn Uebertragung nicht sofort beginnen kann
-- - 220704 BugFix: Zuweisung VALID(1:4) falls Slaves>=5 ist
-- - 230704 SWBANKFAIL-Signale Neu.
-- - 020904 VALID-Signale auf '0', falls Slave nicht aktiviert ist
-- - 210904 BugFix: Zuweisung REGBYTES, bei CRC-Fehler in sReadReg
-- - 230904 Registermode in mbz101 ausgelagert
-- - 270904 EOT geht im Uebergang zu sWaitTimeOut auf '1'
-- - 011004 AGSERR verhindert nicht AGS
-- - 281004 AGSMIN=1 verhindert AGSERR bei Anforderung ueber GETSENS01,aREG
-- - 220605 Kodierung INSTR: 110 <=> 101
-- - 080805 EOT auf Null, wenn Befehl ansteht und SL auf Null ist.
-- - 140809 G108, S132_5 hat gefehlt
-- - 091119 Writereg um einen Takt verzoegert fuer autoinkrement read.
-- Y  Sz : MultiCycleDaten entfernt
-- Y  Sz : MO eingefuegt
-- Y  Sz : HoldCdm verbessert
-- X  Sz : UseTristate und UseLatch durch UseSyncIf ersetzt
-- X  Sz : TE neu
-- X  Sz : NWRADR244r => WRADR244r
-- X  Sz : Clockgating for NWRADR24* and INSTR(1:4)
-- X  Sz : SINGLEBANK neu
-- X  Sz : NER bei Reset auf lo
-- X  Sz : DELAYERR auf STATE0(5), STATE0(6) jetzt nur noch NAGSERR
-- X  Sz : aREG aufsynchronisieren
-- X  Sz : Ueberlauf bei MeasureDelay ueber COKS melden
-- X  Sz : CDM automatisch nach CDMTIMEOUT mit INSTR=101 setzen
-- X  Sz : Uebergang von DATA nach CDM2 sofort, wenn CDM nicht von CDS abhaengt
-- X  Sz : CDM* im Zustand DATA zuruecksetzen
-- X  Sz : D.CDM* fuer CDM* in den Zustaenden CDM und CDM2 verwenden
-- -----------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity mb1 is
  generic (
    BusWidth      : integer := 32;
    Slaves        : integer := 8;
    Channels      : integer := 8;
    UseSyncIf     : integer := 0;
    NumRegs       : integer := 64;
    RamWidth      : integer := 8;
    BankCount     : integer := 2;
    BusyCountLen  : integer := 12;
    BusySCountLen : integer := 8;
    ClkdivSensLen : integer := 5;                 -- Teiler bis (1 oder 10) * 32
    ClkdivAgsLen  : integer := 8;            -- Teiler bis (10 oder 312.5) * 256
    ClkdivRegLen  : integer := 7;                              -- Teiler bis 256
    UseReg245     : integer := 1
  );
  port (
    NRES    : in std_logic;
    CLK     : in std_logic;
    TE      : in std_logic;
    RESERVE : out std_logic_vector(3 downto 0);
    -- Internal bus ------------------------------------------------------------
    RD     : in  std_logic;                                              -- Read
    WR     : in  std_logic;                                             -- Write
    BSEL   : in  std_logic_vector(1 to 4);  -- Byteselect for 16-/ 32-Bit access
    WDATA  : in  std_logic_vector(BusWidth-1 downto 0);     -- Write data to mb1
    ADR    : in  std_logic_vector(3 downto 0);               -- Adressbus intern
    SEL1   : in  std_logic;                                        -- Select mb1
    RDATA1 : out std_logic_vector(BusWidth-1 downto 0);    -- Read data from mb1
    -- Control ram access ------------------------------------------------------
    MANUC : out std_logic;
    WRR   : out std_logic;
    ADRR  : out std_logic_vector(5 downto 0);
    DINR  : out std_logic_vector(7 downto 0);
    DOUTR : in  std_logic_vector(7 downto 0);
    -- Frame-Control -----------------------------------------------------------
    FRAME    : out std_logic;
    PHASE    : out std_logic;
    RECEIVE  : out std_logic;
    SEND     : out std_logic;
    INIT     : out std_logic;
    BANKSELS : out std_logic;
    ENDSALL  : in  std_logic;                  -- Sensordatenuebertragung fertig
    COKS     : in  std_logic;                            -- SD-CRC-Check korrekt
    VALIDS   : in  std_logic_vector(1 to Slaves);                  -- SD-gueltig
    CDS      : in  std_logic_vector(1 to Channels);                  -- CDS-Bits
    -- Channel-Select ----------------------------------------------------------
    D_MASEL    : out std_logic;                       -- MA for selected channel
    D_MAOTHERS : out std_logic;                    -- MA for unselected channels
    CDMSEL     : out std_logic;                      -- CDM for selected channel
    CDMOTHERS  : out std_logic;                   -- CDM for unselected channels
    MOCTRL     : out std_logic;
    ENCLK_MA   : out std_logic;
    SAMPLE     : out std_logic_vector(3 downto 0);
    SLSEL      : in  std_logic;      -- SL vom selektierten Kanal (Registermode)
    SLALL      : in  std_logic_vector(1 downto 0);      -- Und/Oder benutzter SL
    CDSSEL     : in  std_logic;     -- CDS vom selektierten Kanal (Registermode)
    RECCDSALL  : in  std_logic;              -- RECCDS von selektierten Kanaelen
    SSISEL     : in  std_logic;                    -- selektierter Kanal ist SSI
    -- Config ------------------------------------------------------------------
    WNR        : in  std_logic;
    REGADR     : in  std_logic_vector(6 downto 0);
    REGNUM     : in  std_logic_vector(5 downto 0);
    REGVER     : in  std_logic;
    MSEL       : in  std_logic;        -- Auswahl Registerzugriff(1), Befehl (0)
    SLAVEID    : in  std_logic_vector(2 downto 0);
    HOLDCDM    : in  std_logic;           -- CDM bis zum naechsten Zyklus halten
    FREQ       : in  std_logic_vector(7 downto 0);
    FREQAGS    : in  std_logic_vector(7 downto 0);
    BUSYSCOUNT : in  std_logic_vector(7 downto 0);        -- Startbitverzogerung
    SINGLEBANK : in  std_logic;
    -- Ports -------------------------------------------------------------------
    GETSENS : in  std_logic;
    EOT     : out std_logic;
    NER_I   : in  std_logic;
    NER_O   : out std_logic;
    SL      : in  std_logic_vector(1 to Channels)
  );
-- synopsys translate_off
begin
  assert (BusWidth = 8 or BusWidth = 16 or BusWidth = 32)
    report "BusWidth wrong - allowed only 8, 16 and 32!"
    severity failure;
  assert (Slaves >= 1 and Slaves <= 8)
    report "Slaves wrong - allowed only 1..8!"
    severity failure;
  assert (Channels >= 1 and Channels <= 8)
    report "Channels wrong - allowed only 1..8!"
    severity failure;
  assert (Channels <= Slaves)
    report "Channels wrong - must be less or equal Slaves!"
    severity failure;
  assert (UseSyncIf = 0 or UseSyncIf = 1)
    report "UseSyncIf wrong - allowed only 0 and 1!"
    severity failure;
  assert (NumRegs >= 0 and NumRegs <= 64)
    report "NumRegs wrong - allowed only 0 to 64!"
    severity failure;
  assert (BankCount = 1 or BankCount = 2)
    report "BankCount wrong - allowed only 1 and 2!"
    severity failure;
  assert (BusySCountLen >= 0 and BusySCountLen <= 8)
    report "BusyCountLen wrong - allowed only 0 to 8!"
    severity failure;
  assert (ClkdivSensLen >= 0 and ClkdivSensLen <= 5)
    report "ClkdivSensLen wrong - allowed only 1..5!"
    severity failure;
-- synopsys translate_on
end mb1;

library ieee;
use ieee.std_logic_arith.all;

library dlib;
use dlib.dlib_vcomponents.icgo;

library mb;
use mb.mb.tInteger_vector;
use mb.mb.minimum;
use mb.mb_vcomponents.mbz101;

architecture syn of mb1 is
  function getClkdivSensLen(ClkdivSensLen : integer) return natural is
  begin
    if (ClkdivSensLen = 0) then
      return 1;
    elsif (ClkdivSensLen > 4) then   -- fuer ClkdivSensLen<5 muss FREQ(4)=0 sein
      return 4;
    else
      return ClkdivSensLen;
    end if;
  end function;

  function getClkdivAgsLen(ClkdivAgsLen : integer) return natural is
  begin
    if (ClkdivAgsLen = 0) then
      return 1;
    elsif (ClkdivAgsLen > 7) then -- fuer ClkdivSensLen<8 muss FREQAGS(7)=0 sein
      return 7;
    else
      return ClkdivAgsLen;
    end if;
  end function;

  function getClkdivAgsPdLen(ClkdivAgsLen : integer) return natural is
  begin
    if (ClkdivAgsLen < 8) then
      return 5;                                                     -- Faktor 20
    else
      return 10;                                                   -- Faktor 625
    end if;
  end function;

  function getRegCountLen(NumRegs : integer) return natural is
  begin
    if (NumRegs > 32) then
      return 6;
    elsif (NumRegs > 16) then
      return 5;
    elsif (NumRegs > 8) then
      return 4;
    elsif (NumRegs > 4) then
      return 3;
    elsif (NumRegs > 2) then
      return 2;
    else
      return 1;
    end if;
  end function;

  constant UseRegAB    : integer := 1;
  constant UseRegC     : integer := 1;
  constant RegCountLen : integer := getRegCountLen(NumRegs);

  constant ZeroVector : std_logic_vector(1 to 8) := "00000000";
  subtype tClkDivSens is natural range 0 to
    2**getClkdivSensLen(ClkdivSensLen)-1;
  subtype tClkDivSensPD is natural range 0 to 15;     -- predevider for Sens: 10
  subtype tClkDivAGS is natural range 0 to 2**getClkDivAgsLen(ClkDivAgsLen)-1;
  subtype tClkDivAGSPD is natural range 0 to          -- predevider for AGS: 625
    2**getClkDivAgsPdLen(ClkDivAgsLen)-1;
  subtype tBusySCount is natural range 0 to 2**BusySCountLen-1;

  type tMB1State is (sIdle,
                     sInit,                                        -- initialize
                     sRegAB,                    -- transfer register data BiSS-B
                     sFirstClk,                              -- send first clock
                     sSecondClk,                            -- send second clock
                     sBusy,                                   -- send busy on MO
                     sData,                 -- transfer data, CDS not calculated
                     sData2,                    -- transfer data, CDS calculated
                     sCDM,                             -- calculate and send CDM
                     sCDM2,                   -- calculate CDM and transfer data
                     sCDM3,                                          -- send CDM
                     sWaitTimeOut);
  type tStorage is record                                          -- Flip-Flops
    MB1STATE        : tMB1State;                 -- Zustandsmaschine SensorDaten
    PHASE           : std_logic;       -- One MA-period is divided in two phases
    EOT             : std_logic;                          -- End Of Transmission
    NSENSERR        : std_logic;                           -- Fehler Sensordaten
    MASEL           : std_logic;                    -- MA (ausgewaehlte Kanaele)
    MAOTHERS        : std_logic;              -- MA (nicht ausgewaehlte Kanaele)
    MOSTATE         : std_logic_vector(3 downto 0);       -- Statecounter for MO
    CDMSEL          : std_logic;          -- ControlData Master selected channel
    CDMOTHERS       : std_logic;            -- ControlData Master other channels
    CDMTIMEOUTCOUNT : std_logic_vector(3 downto 0); -- 15 cycles for CDM-Timeout
    BUSYSCOUNT      : tBusySCount;    -- Zaehler zur Startbitverzoegerung auf MO
    REG             : std_logic;          -- aREG auf Framezyklus synchronisiert
  end record tStorage;

  signal Q, D          : tStorage;
  signal ENCLK_PHASE_1 : std_logic;
  signal ENCLK_PHASE_0 : std_logic;

  signal STATE0 : std_logic_vector(7 downto 0);       -- REG 240 (stateregister)
--  alias EOT : std_logic is STATE0(0);                   -- End Of Transmission
  alias aREGEND    : std_logic is STATE0(2);            -- end of Register-Cycle
  alias aNREGERR   : std_logic is STATE0(3);    -- Register-Read/Write incorrect
  alias aNSENSERR  : std_logic is STATE0(4);                -- sensorvalue valid
--  alias aNWDERR    : std_logic is STATE0(6);               -- AGSERR or DELAYERR
  alias aNER       : std_logic is STATE0(7);                   -- Error from PAD
  signal NAGSERR   : std_logic;                     -- aAUTOGETSENS not possible
  signal NDELAYERR : std_logic;                               -- Delay too large

  signal STATE1     : std_logic_vector(7 downto 0);   -- REG 241 (stateregister)
  signal STATE2     : std_logic_vector(7 downto 0);   -- REG 242 (stateregister)
  signal REGBYTES   : std_logic_vector(5 downto 0);                  -- REG 243
  signal CDSSELl    : std_logic;                  -- REG 243 (Registermode-Bit)
  signal CDMTIMEOUT : std_logic;                        -- REG 243 (14*CDM='0')

  signal INSTRUCTION : std_logic_vector(7 downto 0); -- REG 244 (instructionreg)
  alias aAUTOGETSENS : std_logic is INSTRUCTION(0); -- automat read of sensordata
  alias aGETSENS1    : std_logic is INSTRUCTION(1);          -- start with CDM=1
  alias aGETSENS0    : std_logic is INSTRUCTION(2);           -- read sensordata
  alias aREG         : std_logic is INSTRUCTION(3);    -- perform registeraccess
  alias aINIT        : std_logic is INSTRUCTION(4); -- initialize slave (lo-puls at MA)
--  alias SWRAMBANK : std_logic is INSTRUCTION(5);             -- SWitch RAMbank
  signal SWRAMBANK  : std_logic;                               -- SWitch RAMbank
  alias aUCREADSENS : std_logic is INSTRUCTION(6);     -- inhibit RAMbank-switch
  alias aBREAK      : std_logic is INSTRUCTION(7); -- interrupt data transmission

  signal STATECH1 : std_logic_vector(7 downto 0);                    -- REG 248
  signal STATECH2 : std_logic_vector(7 downto 0);                    -- REG 249
  signal CDSl     : std_logic_vector(1 to Channels);                -- CDS-Bits
  signal CDSSELl1 : std_logic;                             -- Registerbits Bank1
  signal CDSSELl2 : std_logic;                             -- Registerbits Bank2
  signal CDSl1    : std_logic_vector(1 to Channels);          -- CDS-bits Bank1
  signal CDSl2    : std_logic_vector(1 to Channels);          -- CDS-bits Bank2

  signal MAREG        : std_logic;                         -- MA im Registermode
  signal NEXTPHASE    : std_logic;                   -- MA toggels in SensorMode
  signal NEXTBITC     : std_logic;              -- naechstes Regsiterbit Model C
  signal NEXTAGS      : std_logic;      -- Next Sensorcycle in aAUTOGETSENS Mode
  signal AGSMIN       : std_logic;      -- Minimale AGS-Zeit (sobald SLANDr='1')
  signal AGSINFINITE  : std_logic;  -- Unendliche AGS-Zeit (sobald GETSENSr='1')
  signal CLKDIVSENS   : tClkDivSens;         -- clockdivider for sensordata-read
  signal CLKDIVSENSPD : tClkDivSensPD;    -- clockpredivider for sensordata-read
  signal CLKDIVAGS    : tClkDivAGS;             -- clockdivider for aAUTOGETSENS
  signal CLKDIVAGSPD  : tClkDivAGSPD;        -- clockpredivider for aAUTOGETSENS
  signal GETSENSr     : std_logic;

  -- SONSTIGE SIGNALE
  signal SLSELr       : std_logic;
  signal SLALLr       : std_logic_vector(1 downto 0);
  signal NWR          : std_logic;
  signal NADR241      : std_logic;
  signal NWRADR241_1    : std_logic;
  signal NWRADR241_CE_1 : std_logic;
  signal NWRADR241_2    : std_logic;
  signal NWRADR241_CE_2 : std_logic;
  signal NADR242      : std_logic;
  signal NWRADR242_1    : std_logic;
  signal NWRADR242_CE_1 : std_logic;
  signal NWRADR242_2    : std_logic;
  signal NWRADR242_CE_2 : std_logic;
  signal NADR244      : std_logic;
  signal NWRADR244    : std_logic; -- write-signal for writing instruction-REG.
  signal NWRADR244_CE : std_logic;
  signal WRADR244r    : std_logic; -- write-signal for writing instruction-REG.
  signal NADR245      : std_logic;
  signal NWRADR245    : std_logic;
  signal RESET_INST_31 : std_logic;
  signal RESET_INST_4  : std_logic;
  signal DBO1i        : std_logic_vector(BusWidth-1 downto 0);
  signal BANKSELSi    : std_logic;
  signal FRAME_I      : std_logic;
  signal SWBANKFAILS  : std_logic;  -- Ram-Bank konnte nicht umgeschaltet werden
  signal VALIDSENS    : std_logic_vector(1 to Slaves);
  signal VALIDSENS1   : std_logic_vector(1 to Slaves);                  -- Bank1
  signal VALIDSENS2   : std_logic_vector(1 to Slaves);                  -- Bank2
  signal FREQS        : std_logic_vector(3 downto 0);
  signal MAFS         : std_logic;                                -- Force MASEL
  signal MAFO         : std_logic;                             -- Force MAOTHERS
  signal MAVS         : std_logic;                       -- Value to force MASEL
  signal MAVO         : std_logic;                    -- Value to force MAOTHERS
  signal EXECREG      : std_logic;
  signal INITREG      : std_logic;
  signal PROCREG      : std_logic;
  signal DISCHECK     : std_logic;
  signal D_REGEND     : std_logic;
  signal SENSEND      : std_logic;      -- SensRead beendet => Daten uebernehmen
  signal DISCHECKREGC : std_logic;               -- Slaveantwort nicht auswerten
  signal Q_RESERVE    : std_logic_vector(3 downto 0);
begin

  X101 : mbz101
    generic map (
      UseRegAB     => UseRegAB,
      UseRegC      => UseRegC,
      RegCountLen  => RegCountLen,
      BusyCountLen => BusyCountLen,
      ClkdivRegLen => ClkdivRegLen
    )
    port map (
      CLK       => CLK,
      NRES      => NRES,
      WNR       => WNR,
      REGADR    => REGADR,
      REGNUM    => REGNUM(RegCountLen-1 downto 0),
      REGVER    => REGVER,
      MSEL      => MSEL,
      SLAVEID   => SLAVEID,
      SLSELR    => SLSELR,
      REGSEL    => CDSSEL,
      EXECREG   => EXECREG,
      INITREG   => INITREG,
      DISCHECK  => DISCHECKREGC,
      Q_MA      => Q.MASEL,
      NEXTMA    => NEXTPHASE,
      NEXTBITC  => NEXTBITC,
      DOUTR     => DOUTR(7 downto 0),
      FREQR     => FREQ(7 downto 5),
      MAREG     => MAREG,
      NDELAYERR => NDELAYERR,
      NREGERR   => aNREGERR,
      REGEND    => aREGEND,
      D_REGEND  => D_REGEND,
      REGBYTES  => REGBYTES(RegCountLen-1 downto 0),
      PROCREG   => PROCREG,
      DINR      => DINR(7 downto 0),
      WRR       => WRR,
      ADRR      => ADRR(RegCountLen-1 downto 0)
    );

  lNEXTPHASE_SAMPLE: process (CLKDIVSENS, FREQ, FREQS, Q, CLKDIVSENSPD) is
  begin
    NEXTPHASE <= '0';
    SAMPLE    <= (others => '0');
    if (ClkdivSensLen = 0 or unsigned(FREQS) = 0) then
      NEXTPHASE <= '1';
      SAMPLE    <= Q.PHASE & Q.PHASE & not(Q.PHASE) & not(Q.PHASE);
    elsif (FREQ(4) = '0' or CLKDIVSENSPD >= 9 or ClkdivSensLen < 5) then
      if (CLKDIVSENS >= unsigned(FREQS)) then
        NEXTPHASE <= '1';
        if (Q.PHASE = '0') then
          SAMPLE(1) <= '1';
        else
          SAMPLE(3) <= '1';
        end if;
      elsif (CLKDIVSENS = unsigned(FREQS(FREQS'high downto 1))) then
        if (Q.PHASE = '0') then
          SAMPLE(0) <= '1';
        else
          SAMPLE(2) <= '1';
        end if;
      end if;
    end if;
  end process lNEXTPHASE_SAMPLE;

  P101: process(NRES, CLK)                                                  -- Q
  begin
    if (NRES = '0') then
      Q.MB1STATE        <= sIdle;
      Q.EOT             <= '1';
      Q.NSENSERR        <= '1';
      Q.MOSTATE         <= "0000";
      Q.CDMTIMEOUTCOUNT <= (0 => '0', others => '1');
      Q.BUSYSCOUNT      <= 0;
      Q.PHASE           <= '0';
      Q.MASEL           <= '1';
      Q.MAOTHERS        <= '1';
      Q.CDMSEL          <= '0';
      Q.CDMOTHERS       <= '0';
      Q.REG             <= '0';
    elsif (rising_edge(CLK)) then
      if (ENCLK_PHASE_1 = '1') then
        Q <= D;
      end if;
      if (ENCLK_PHASE_0 = '1') then
        Q.PHASE     <= D.PHASE;
        Q.MASEL     <= D.MASEL;
        Q.MAOTHERS  <= D.MAOTHERS;
        Q.CDMSEL    <= D.CDMSEL;
        Q.CDMOTHERS <= D.CDMOTHERS;
        Q.REG       <= D.REG;
      end if;
      if (Channels = 1) then
        Q.MAOTHERS <= '1';
      end if;
    end if;
  end process;

  P102: process(D, Q, INSTRUCTION, GETSENSr, CDSSEL, STATE0, SSISEL,
                ENCLK_PHASE_1, ENCLK_PHASE_0,
                NEXTAGS, WRADR244r, SLALLr, REGVER, MAREG, PROCREG,
                NEXTPHASE, ENDSALL, RECCDSALL, COKS, D_REGEND,
                HOLDCDM, BUSYSCOUNT)
      variable vCDM : std_logic;
  begin
    D             <= Q;
    ENCLK_PHASE_1 <= '1';
    ENCLK_PHASE_0 <= '1';
    RECEIVE       <= '0';
    SEND          <= '0';
    FRAME_I       <= '0';
    MOCTRL        <= '1';

    EXECREG    <= '0';
    INITREG    <= '0';
    DISCHECK   <= '0';
    vCDM := '0';
    SENSEND    <= '0';
    NEXTBITC   <= '0';

    if (aBREAK = '1' and WRADR244r = '0') then
      D.MB1STATE        <= sIdle;
      D.EOT             <= '1';
      D.PHASE           <= '0';
      D.MASEL           <= '1';
      D.MAOTHERS        <= '1';
      D.MOSTATE         <= "0000";
      INITREG           <= '1';
      D.NSENSERR        <= '1';
      D.CDMTIMEOUTCOUNT <= (0 => '0', others => '1');
      D.BUSYSCOUNT      <= 0;
      D.CDMSEL          <= '0';
      D.CDMOTHERS       <= '0';
      D.REG             <= '0';
    else
      case Q.MB1STATE is

        when sIdle =>
          D.EOT   <= '1';
          D.PHASE <= '1';
          if (HOLDCDM = '0') then
            D.MASEL <= '1';
            D.MAOTHERS   <= '1';
          end if;
          D.MOSTATE    <= "0000";
          D.BUSYSCOUNT <= 0;
          D.REG        <= aREG;
          if (Q.PHASE='0') then
            null; -- wait
          elsif (aINIT = '1' and WRADR244r = '0') then
             D.CDMSEL    <= '0';
             D.CDMOTHERS <= '0';
            if (HOLDCDM = '0') then
              D.MASEL      <= '0';
              D.MAOTHERS   <= '0';
            else
              D.MASEL      <= '1';
              D.MAOTHERS   <= '1';
            end if;
            if (REGVER = '1') then                               -- BiSS Model C
              D.MB1STATE        <= sFirstClk;
              D.PHASE <= '0';
              D.CDMTIMEOUTCOUNT <= (0 => '0', others => '1'); -- reset CDMTIMEOUT
              D.MASEL      <= '1';                -- kurzen High-Puls vermeiden!
              D.MAOTHERS   <= '1';
            else                                               -- BiSS Model A,B
              D.MB1STATE        <= sInit;
              D.CDMTIMEOUTCOUNT <= (others => '0');            -- set CDMTIMEOUT
            end if;
            D.EOT      <= '0';
            INITREG    <= '1';
            D.NSENSERR <= '1';
          elsif (GETSENSr = '1' or
                 (aGETSENS0 = '1' and aAUTOGETSENS = '0' and WRADR244r = '0') or
                 (aGETSENS1 = '1' and aAUTOGETSENS = '0' and WRADR244r = '0') or
                 (aREG = '1' and REGVER = '1' and aAUTOGETSENS = '0' and WRADR244r = '0')
                 or
                 (aAUTOGETSENS = '1' and NEXTAGS = '1' and WRADR244r = '0')) then
            D.PHASE <= '0';
            D.EOT <= '0';
            D.MASEL      <= '1';                  -- kurzen High-Puls vermeiden!
            D.MAOTHERS   <= '1';
            D.MB1STATE <= sFirstClk;
          elsif (aREG = '1' and REGVER = '0' and WRADR244r = '0') then
            D.CDMSEL    <= '0';
            D.CDMOTHERS <= '0';
            if (SLALLr(1) = '1') then                    -- wait without TimeOut
              if (HOLDCDM = '0') then
                D.MASEL      <= '0';
                D.MAOTHERS   <= '0';                          -- aINIT auch hier
              else
                D.MASEL      <= '1';
                D.MAOTHERS   <= '1';
              end if;
              D.MB1STATE        <= sInit;
              D.EOT             <= '0';
              INITREG           <= '1';
              D.NSENSERR        <= '1';
              D.CDMTIMEOUTCOUNT <= (others => '0');            -- set CDMTIMEOUT
            end if;
          end if;
        ------------------------------------------------------------------------
        when sInit =>
          D.PHASE <= '1';
          D.EOT <= '0';
          if (NEXTPHASE = '1') then
            if (Q.MOSTATE(1 downto 0) = "11") then
              MOCTRL <= '0';
            else
              D.MOSTATE <= unsigned(Q.MOSTATE) + 1;
            end if;
            D.MASEL      <= '0';
            D.MAOTHERS   <= '0';
            if (Q.MOSTATE(1 downto 0) /= "00") then
              if (REGVER = '1') then                                  -- Model C
                D.MASEL      <= '1';
                D.MAOTHERS   <= '1';
                D.MB1STATE <= sData;
              elsif (SLALLr(0) = '0') then                -- slaveanswer correct
                if (Q.REG = '1') then                     -- Watchdog for RegAB?
                  D.MASEL      <= '1';
                  D.MAOTHERS   <= '1';
                  D.MOSTATE    <= "0000";
                  D.MB1STATE   <= sRegAB;
                  EXECREG      <= '1';
                else
                  D.MASEL      <= '1';
                  D.MAOTHERS   <= '1';
                  --MOCTRL <='1'; -- Verzoegerung an MO
                  D.MOSTATE <= "0000";
                  D.MB1STATE <= sIdle;
                  D.EOT      <= '1';
                end if;
              end if;
            end if;
          end if;
        ------------------------------------------------------------------------
        when sFirstClk =>
          ENCLK_PHASE_0 <= NEXTPHASE and not(Q.PHASE);
          ENCLK_PHASE_1 <= NEXTPHASE and Q.PHASE;
          D.MB1STATE    <= sSecondClk;
          D.PHASE       <= not(Q.PHASE);
          D.MASEL       <= Q.PHASE;
          D.MAOTHERS    <= Q.PHASE;
          D.BUSYSCOUNT  <= conv_integer(unsigned(BUSYSCOUNT));
          FRAME_I       <= '1';
          if (SSISEL='1') then
            D.MB1STATE <= sData;
          else
            D.MB1STATE    <= sSecondClk;
          end if;
        ------------------------------------------------------------------------
        when sSecondClk =>
          ENCLK_PHASE_0 <= NEXTPHASE and not(Q.PHASE);
          ENCLK_PHASE_1 <= NEXTPHASE and Q.PHASE;
          D.PHASE       <= not(Q.PHASE);
          D.MASEL       <= Q.PHASE;
          D.MAOTHERS    <= Q.PHASE;
          FRAME_I       <= '1';
          if (aINIT = '1') then
            D.MB1STATE <= sWaitTimeOut;
            RECEIVE <= '1';
          elsif ((Q.REG='1' or PROCREG='1') and
                 REGVER='1' and aGETSENS0='1' and aGETSENS1='1') then
            D.MB1STATE <= sCDM;
          else
            RECEIVE <= '1';
            if (Q.BUSYSCOUNT = 0) then
              D.MB1STATE <= sData;
              SEND       <= '1';
            else
              MOCTRL       <= '0';
              D.MB1STATE   <= sBusy;
              D.BUSYSCOUNT <= Q.BUSYSCOUNT - 1;
            end if;
          end if;
        ------------------------------------------------------------------------
        when sBusy =>
          ENCLK_PHASE_0 <= NEXTPHASE and not(Q.PHASE);
          ENCLK_PHASE_1 <= NEXTPHASE and Q.PHASE;
          D.PHASE       <= not(Q.PHASE);
          D.MASEL       <= Q.PHASE;
          D.MAOTHERS    <= Q.PHASE;
          FRAME_I       <= '1';
          RECEIVE       <= '1';
          if (Q.BUSYSCOUNT = 0) then
            D.MB1STATE <= sData;
            MOCTRL     <= '1';
            SEND       <= '1';
          else
            D.BUSYSCOUNT <= Q.BUSYSCOUNT - 1;
            MOCTRL       <= '0';
          end if;
        ------------------------------------------------------------------------
        when sData | sData2 =>
          ENCLK_PHASE_0 <= NEXTPHASE and not(Q.PHASE);
          ENCLK_PHASE_1 <= NEXTPHASE and Q.PHASE;
          D.PHASE       <= not(Q.PHASE);
          D.MASEL       <= Q.PHASE;
          D.MAOTHERS    <= Q.PHASE;
          MOCTRL        <= '0';
          FRAME_I       <= '1';
          RECEIVE       <= '1';
          SEND          <= '1';
          D.EOT         <= '0';
          if (Q.MB1STATE = sData) then
            D.CDMSEL <= '0';                                -- CDM zuruecksetzen
            D.CDMOTHERS <= '0';
            if (ENDSALL = '1') then                             -- Frame beendet
              D.MB1STATE <= sCDM;                      -- calculate and send CDM
            elsif (RECCDSALL = '1') then                        -- CDM empfangen
              D.MB1STATE <= sCDM2;            -- claculate CDM and transfer data
            elsif (    PROCREG = '0'
                   and not(Q.REG='0' and aGETSENS1='1' and aGETSENS0='1')) then
              D.MB1STATE <= sCDM2;                -- CDM is independant from CDS
            end if;
          else -- (Q.MB1STATE = sData2)
            if (ENDSALL = '1') then                             -- Frame beendet
              D.MB1STATE <= sCDM3;                                   -- send CDM
            end if;
          end if;
        ------------------------------------------------------------------------
        when sCDM | sCDM2 | sCDM3 =>
          ENCLK_PHASE_0 <= NEXTPHASE and not(Q.PHASE);
          ENCLK_PHASE_1 <= NEXTPHASE and Q.PHASE;
          D.PHASE       <= not(Q.PHASE);
          FRAME_I       <= '1';
          RECEIVE       <= '1';
          SEND          <= '1';
          -- calculate CDM -----------------------------------------------------
          if (Q.MB1STATE = sCDM or Q.MB1STATE = sCDM2) then
            -- Set vCDM, EXECREG and INITREG
            if (aINIT = '1') then                                  -- Initialize
              INITREG <= '1';
            elsif (PROCREG = '1') then                -- Registertransfer active
              vCDM := MAREG;
            elsif (Q.REG = '1' and                     -- Start Registertransfer
                   not(aGETSENS1 = '1' and aGETSENS0 = '0')) then
              if (Q.CDMTIMEOUTCOUNT = "0000") then
                vCDM := '1';
                if (ENCLK_PHASE_1 = '1') then
                  EXECREG <= '1';
                end if;
              else
                INITREG <= '1';
              end if;
            elsif (Q.REG = '1' and aGETSENS1 = '1' and aGETSENS0 = '0') then -- CDM='1' after CDMTIMEOUT
              if (Q.CDMTIMEOUTCOUNT = "0000") then
                vCDM := '1';
              end if;
            elsif (Q.REG = '0' and aGETSENS1 = '1' and aGETSENS0 = '0') then -- CDM='1'
              vCDM := '1';
            elsif (Q.REG = '0' and aGETSENS1 = '1' and aGETSENS0 = '1') then -- CDM=!CDS
              vCDM := not(CDSSEL);
            end if;
            if ((Q.REG = '1' and REGVER = '1' and aGETSENS0 = '1' and aGETSENS1 = '1') or
                aINIT = '1') then
              DISCHECK <= '1';
            end if;
            -- set CDM
            if (ENCLK_PHASE_0 = '1') then
              D.CDMSEL <= vCDM;
              if (Q.CDMTIMEOUTCOUNT = "0000") then
                D.CDMOTHERS <= vCDM;
              else
                D.CDMOTHERS <= '0';
              end if;
              NEXTBITC <= '1';
            end if;
          end if;
          -- send CDM ----------------------------------------------------------
          if (Q.MB1STATE = sCDM or Q.MB1STATE = sCDM3) then
            MOCTRL <= '1';
            D.EOT  <= '1';
            if (HOLDCDM = '1') then
              D.MB1STATE <= sIdle;
            else
              D.MB1STATE <= sWaitTimeOut;
            end if;
            if ((Q.REG = '1' and REGVER = '1' and aGETSENS0 = '1' and aGETSENS1 = '1') or
                aINIT = '1') then
              null;
            else
              if (ENCLK_PHASE_1 = '1') then
                SENSEND <= '1';                      -- CDS und VALIDBITS setzen
                if (COKS /= '1') then
                  D.NSENSERR <= '0';
                else
                  D.NSENSERR <= '1';
                end if;
              end if;
            end if;
            if (ENCLK_PHASE_0 = '1') then
              if (   (Q.MB1STATE = sCDM  and vCDM  = '1')
                  or (Q.MB1STATE = sCDM3 and Q.CDMSEL = '1')) then
                D.MASEL   <= '0';
                if (Q.CDMTIMEOUTCOUNT = "0000") then
                  D.MAOTHERS   <= '0';    -- Cyclestart an allen Kanaelen senden
                else
                  D.MAOTHERS   <= '1';
                end if;
              else
                D.MASEL      <= '1';
                D.MAOTHERS   <= '1';
              end if;
            end if;
            -- set CDMTIMEOUTCOUNT
            if (Q.CDMSEL= '1') then
              D.CDMTIMEOUTCOUNT <= (0 => '0', others => '1');
            else
              if (Q.CDMTIMEOUTCOUNT /= "0000") then
                D.CDMTIMEOUTCOUNT <= unsigned(Q.CDMTIMEOUTCOUNT) - 1;
              end if;
            end if;
          else -- (Q.MB1STATE = sCDM2)                          -- transmit data
            D.MASEL      <= Q.PHASE;
            D.MAOTHERS   <= Q.PHASE;
            MOCTRL       <= '0';
            D.EOT        <= '0';
            D.MB1STATE   <= sData2;
          end if;

        when sWaitTimeOut =>
          ENCLK_PHASE_0 <= NEXTPHASE and not(Q.PHASE);
          ENCLK_PHASE_1 <= NEXTPHASE and Q.PHASE;
          D.PHASE       <= not(Q.PHASE);
          if (aINIT='1') then
            FRAME_I  <= '1';
            RECEIVE <='1';
            if (ENCLK_PHASE_1 = '1' and ENDSALL = '1') then      -- Ack received
              SENSEND <= '1';
              D.EOT <= '1';
            end if;
          elsif (SLALLr(1) = '1') then
            D.EOT <= '1';
            D.MB1STATE <= sIdle;
            D.MASEL    <= '1';
            D.MAOTHERS <= '1';
          end if;

        when sRegAB =>
          D.MASEL      <= MAREG;
          D.MAOTHERS   <= '1';
          D.PHASE      <= '1';
          D.EOT        <= '0';
          if (Q.MASEL = '0' and MAREG = '1') then           -- SlaveID=0 belegen
            if (Q.MOSTATE < "1001") then
              D.MOSTATE <= unsigned(Q.MOSTATE) + 1;
            end if;
            if (Q.MOSTATE = "1000") then
              MOCTRL <='0';
            end if;
          else
            if (Q.MOSTATE = "0000") then
              MOCTRL <='0';
            end if;
          end if;
          if (Q.MOSTATE >= "1001") then
            MOCTRL <= '0';
          end if;
          if (D_REGEND = '1') then
            D.EOT      <= '1';
            D.MB1STATE <= sIdle;
          end if;

      end case;
      if (ENCLK_PHASE_1 = '1' and Q.EOT = '0' and D.EOT = '1') then
        if (aAUTOGETSENS = '0') then
          D.REG <= '0';
        end if;
      end if;
      if (D_REGEND = '1' and aREG = '1') then
        D.REG <= '0';
      end if;
    end if;
  end process;

  G103_1 : if (UseSyncIf = 1) generate
    P103_1: process(NRES, CLK)                        -- INSTRUCTION(7) = aBREAK
    begin
      if (NRES = '0') then
        aBREAK <= '0';
      elsif (rising_edge(CLK)) then
        if (NWRADR244 = '0') then
          aBREAK <= WDATA(7);
        elsif (Q.MB1STATE = sIdle) then
          aBREAK <= '0';
        end if;
      end if;
    end process;
  end generate;

  G103_0 : if (UseSyncIf = 0) generate
    P103_0: process(NRES, NWRADR244, TE, CLK, WDATA)  -- INSTRUCTION(7) = aBREAK
    begin
      if (NRES = '0') then
        aBREAK <= '0';
      elsif (NWRADR244 = '0' and TE = '0') then
        aBREAK <= WDATA(7);
      elsif (rising_edge(CLK)) then
        if (Q.MB1STATE = sIdle) then
          aBREAK <= '0';
        end if;
      end if;
    end process;
  end generate;

  G104_1 : if (UseSyncIf = 1) generate
    P104_1: process(NRES, CLK)
    -- INSTRUCTION(6:5,0) = aUCREADSENS, SWRAMBANK, aAUTOGETSENS
    begin
      if (NRES = '0') then
        aAUTOGETSENS   <= '0';
        INSTRUCTION(5) <= '0';
        aUCREADSENS    <= '0';
      elsif (rising_edge(CLK)) then
        if (NWRADR244 = '0') then
          aAUTOGETSENS   <= WDATA(0);
          INSTRUCTION(5) <= WDATA(5);
          aUCREADSENS    <= WDATA(6);
        end if;
        -- This part was moved to inside the clocked part.  Vivado does not like
        -- mixing sync and async assignments.
        if (BankCount = 1) then
          INSTRUCTION(5) <= '0';
          aUCREADSENS    <= '0';
        end if;
      end if;
    end process;
  end generate;

  G104_0 : if (UseSyncIf = 0) generate
    P104_0: process(NRES, WR)
    -- INSTRUCTION(6:5,0) = aUCREADSENS, SWRAMBANK, aAUTOGETSENS
    begin
      if (NRES = '0') then
        aAUTOGETSENS   <= '0';
        INSTRUCTION(5) <= '0';
        aUCREADSENS    <= '0';
      elsif (falling_edge(WR)) then
        if (BSEL(1) = '1' and NADR244 = '0') then
          aAUTOGETSENS   <= WDATA(0);
          INSTRUCTION(5) <= WDATA(5);
          aUCREADSENS    <= WDATA(6);
        end if;
        -- This part was moved to inside the clocked part.  Vivado does not like
        -- mixing sync and async assignments.
        if (BankCount = 1) then
          INSTRUCTION(5) <= '0';
          aUCREADSENS    <= '0';
        end if;
      end if;
    end process;
  end generate;

  G105_0 : if (UseSyncIf = 1) generate
    -- INSTRUCTION(4:1) = aINIT, aREG, aGETSENS0, aGETSENS1
    P105: process(NRES, CLK)
    begin
      if (NRES = '0') then
        aGETSENS1 <= '0';
        aGETSENS0 <= '0';
        aREG      <= '0';
        aINIT     <= '0';
      elsif (rising_edge(CLK)) then
        if (NWRADR244 = '0') then
          aGETSENS1 <= WDATA(1);
          aGETSENS0 <= WDATA(2);
          aREG      <= WDATA(3);
          aINIT     <= WDATA(4);
        else
          if (ENCLK_PHASE_1 = '1' and Q.EOT = '0' and D.EOT = '1') then
            aINIT <= '0';
            if (aAUTOGETSENS = '0') then
              aGETSENS1 <= '0';
              aGETSENS0 <= '0';
              aREG      <= '0';
            end if;
          end if;
          if (D_REGEND = '1' and aREG = '1') then
            aGETSENS1 <= '0';
            aGETSENS0 <= '0';
            aREG      <= '0';
          end if;
        end if;
      end if;
    end process;
  end generate;

  G105_1 : if (UseSyncIf = 0) generate
    -- INSTRUCTION(4:1) = aINIT, aREG, aGETSENS0, aGETSENS1
    lRESET_INST: process(NRES, CLK)
    begin
      if (NRES='0') then
        RESET_INST_31 <= '0';
        RESET_INST_4  <= '0';
      elsif (rising_edge(CLK)) then
        RESET_INST_31 <= '0';
        RESET_INST_4  <= '0';
        if (ENCLK_PHASE_1='1' and Q.EOT='0' and D.EOT='1') then
          RESET_INST_4 <= '1';
          if (aAUTOGETSENS='0') then
            RESET_INST_31 <= '1';
          end if;
        end if;
        if (D_REGEND = '1' and aREG = '1') then
          RESET_INST_31 <= '1';
        end if;
      end if;
    end process;

    P105_1: process(NRES, RESET_INST_31, TE, WR)
    begin
      if (NRES = '0' or (RESET_INST_31 = '1' and TE = '0')) then
        aGETSENS1 <= '0';
        aGETSENS0 <= '0';
        aREG      <= '0';
      elsif (falling_edge(WR)) then
        if (BSEL(1)='1' and NADR244='0') then
          aGETSENS1 <= WDATA(1);
          aGETSENS0 <= WDATA(2);
          aREG      <= WDATA(3);
        end if;
      end if;
    end process;

    P105_4: process(NRES, RESET_INST_4, TE, WR)
    begin
      if (NRES = '0' or (RESET_INST_4 = '1' and TE ='0')) then
        aINIT <= '0';
      elsif (falling_edge(WR)) then
        if (BSEL(1)='1' and NADR244='0') then
          aINIT <= WDATA(4);
        end if;
      end if;
    end process;
  end generate;

  G106_0 : if (UseSyncIf = 1 and UseReg245 = 1) generate
    P106_0: process(NRES, CLK)              -- Q_RESERVE, MAFS, MAVS, MAFO, MAVO
    begin
      if (NRES = '0') then
        Q_RESERVE <= (others => '0');
        MAFS      <= '0';
        MAVS      <= '0';
        MAFO      <= '0';
        MAVO      <= '0';
      elsif (rising_edge(CLK)) then
        if (NWRADR245 = '0') then
          if (BusWidth = 8) then
            Q_RESERVE <= WDATA(3 downto 0);
            MAFS      <= WDATA(4);
            MAVS      <= WDATA(5);
            MAFO      <= WDATA(6);
            MAVO      <= WDATA(7);
          else
            Q_RESERVE <= WDATA(11 downto 8);
            MAFS      <= WDATA(12);
            MAVS      <= WDATA(13);
            MAFO      <= WDATA(14);
            MAVO      <= WDATA(15);
          end if;
        end if;
      end if;
    end process;
  end generate;

  G106_1 : if (UseSyncIf = 0 and UseReg245 = 1) generate
    P106_1: process(NRES, WR)                      -- REGISTER 245
    begin
      if (NRES = '0') then
        Q_RESERVE <= (others => '0');
        MAFS      <= '0';
        MAVS      <= '0';
        MAFO      <= '0';
        MAVO      <= '0';
      elsif (falling_edge(WR)) then
        if (BSEL(2) = '1' and NADR245 = '0') then
          if (BusWidth = 8) then
            Q_RESERVE <= WDATA(3 downto 0);
            MAFS      <= WDATA(4);
            MAVS      <= WDATA(5);
            MAFO      <= WDATA(6);
            MAVO      <= WDATA(7);
          else
            Q_RESERVE <= WDATA(11 downto 8);
            MAFS      <= WDATA(12);
            MAVS      <= WDATA(13);
            MAFO      <= WDATA(14);
            MAVO      <= WDATA(15);
          end if;
        end if;
      end if;
    end process;
  end generate;

  G106_2 : if (UseReg245 = 0) generate
    Q_RESERVE <= (others => '0');
    MAFS      <= '0';
    MAVS      <= '0';
    MAFO      <= '0';
    MAVO      <= '0';
  end generate;

  G124 : if (ClkdivSensLen /= 0) generate
    P107a: process(NRES, CLK)                       -- CLKDIVSENS, CLKDIVSNESSPD
    begin
      if (NRES = '0') then
        CLKDIVSENS   <= 0;
        CLKDIVSENSPD <= 0;
      elsif (rising_edge(CLK)) then
        if (Q.MB1STATE = sIdle) then
          CLKDIVSENS   <= 0;
          CLKDIVSENSPD <= 0;
        else
          if (FREQ(4) = '1' and CLKDIVSENSPD < 9 and ClkdivSensLen = 5) then
            -- predivider 1:10 for 1us-grid
            CLKDIVSENSPD <= CLKDIVSENSPD + 1;
          else
            CLKDIVSENSPD <= 0;
            if (CLKDIVSENS < unsigned(FREQS)) then
              CLKDIVSENS <= CLKDIVSENS + 1;
            else
              CLKDIVSENS <= 0;
            end if;
          end if;
        end if;
      end if;
    end process;
  end generate;

  G125 : if (ClkdivAgsLen /= 0) generate
    P107b: process(NRES, CLK)                          -- CLKDIVAGS, CLKDIVAGSPD
    begin
      if (NRES = '0') then
        CLKDIVAGS   <= 0;
        CLKDIVAGSPD <= 0;
      elsif (rising_edge(CLK)) then
        if (((FREQAGS(7) = '0' or ClkDivAgsLen < 8) and CLKDIVAGSPD < 19) or
            ((FREQAGS(7) = '1' and ClkDivAgsLen = 8) and CLKDIVAGSPD < 624)) then
          -- predivider 1:20/1:625 for 1us/31.25us-grid
          CLKDIVAGSPD <= CLKDIVAGSPD + 1;
        else
          CLKDIVAGSPD <= 0;
          if (CLKDIVAGS < unsigned(FREQAGS(6 downto 0))) then
            CLKDIVAGS <= CLKDIVAGS + 1;
          else
            CLKDIVAGS <= 0;
          end if;
        end if;
      end if;
    end process;
  end generate;

  P108: process(NRES, CLK)                           -- GETSENSr, SLSELr, SLALLr
  begin
    if (NRES = '0') then
      GETSENSr <= '0';
      SLSELr   <= '1';
      SLALLr   <= "11";
    elsif (rising_edge(CLK)) then
      GETSENSr <= GETSENS;
      SLSELr   <= SLSEL;
      SLALLr   <= SLALL;
    end if;
  end process;

  G107_0 : if (UseSyncIf = 1) generate
    P109_0: process(NRES, CLK)                                      -- WRADR244r
    begin
      if (NRES = '0') then
        WRADR244r <= '0';
      elsif (rising_edge(CLK)) then
        WRADR244r <= not(NWRADR244);
      end if;
    end process;
  end generate;
  G107_1 : if (UseSyncIf = 0) generate
    P109_1: process(NRES, NWRADR244, TE, CLK)                       -- WRADR244r
    begin
      if (NRES = '0') then
        WRADR244r <= '0';
      elsif (NWRADR244 = '0' and TE = '0') then
        WRADR244r <= '1';
      elsif (rising_edge(CLK)) then
        WRADR244r <= not(NWRADR244);
      end if;
    end process;
  end generate;

  G123_1 : if (BankCount = 1) generate
    BANKSELSi   <= '0';
    SWBANKFAILS <= '0';
    CDSSELl1    <= CDSSEL;
    CDSSELl2    <= CDSSEL;
    CDSl1       <= CDS;
    CDSl2       <= CDS;
  end generate;

  G123_2 : if (BankCount = 2) generate
    P110: process(NRES, CLK)                           -- BANKSELSi, SWBANKFAILS
                                             -- CDSSELl1, CDSSELl2, CDSl1, CDSl2
    begin
      if (NRES = '0') then
        BANKSELSi   <= '0';
        SWBANKFAILS <= '0';
        CDSSELl1    <= '0';
        CDSSELl2    <= '0';
        CDSl1       <= (others => '0');
        CDSl2       <= (others => '0');
      elsif (rising_edge(CLK)) then
        if (SENSEND = '1') then
          if ((BANKSELSi xor SWRAMBANK) = '0') then
            CDSSELl2 <= CDSSEL;
            CDSl2    <= CDS;
          else
            CDSSELl1 <= CDSSEL;
            CDSl1    <= CDS;
          end if;
          if (aUCREADSENS = '0') then
            BANKSELSi   <= not(BANKSELSi);
            SWBANKFAILS <= '0';
          else
            SWBANKFAILS <= '1';
          end if;
        else
          if (SWBANKFAILS = '1' and Q.MB1STATE /= sData and Q.MB1STATE /= sData2
              and aUCREADSENS = '0' and WRADR244r = '0') then
            BANKSELSi   <= not(BANKSELSi);
            SWBANKFAILS <= '0';
          end if;
        end if;
        if (SINGLEBANK = '1') then
          BANKSELSi <= '0';
        end if;
      end if;
    end process;
  end generate;

  G122_1 : if (UseSyncIf = 0) generate
    P111_1: process(NRES, NWRADR244, TE, CLK)                         -- NAGSERR
    begin
      if (NRES = '0' or (NWRADR244 = '0' and TE = '0')) then
        NAGSERR <= '1';
      elsif (rising_edge(CLK)) then
        if (SENSEND = '1' and Q.MB1STATE = sWaitTimeOut and aINIT = '1') then
          if (COKS = '0') then
            NAGSERR <= '0';
          end if;
        end if;
        if ((GETSENSr = '1' and AGSMIN = '0') or
            (aGETSENS0 = '1' and aAUTOGETSENS = '0' and AGSMIN = '0' and WRADR244r = '0') or
            (aGETSENS1 = '1' and aAUTOGETSENS = '0' and AGSMIN = '0' and WRADR244r = '0') or
            (aREG = '1' and REGVER = '1' and aAUTOGETSENS = '0' and AGSMIN = '0' and
             WRADR244r = '0')) then
          if ((Q.MB1STATE = sIdle and SLALLr(1) = '0') or
              Q.MB1STATE = sWaitTimeOut) then
            NAGSERR <= '0';
          end if;
        end if;
        if (aAUTOGETSENS = '1' and NEXTAGS = '1' and AGSMIN = '0' and
            WRADR244r = '0') then
          if (Q.MB1STATE /= sIdle or SLALLr(1) = '0') then
            NAGSERR <= '0';
          end if;
        end if;
      end if;
    end process;
  end generate;
  G122_0 : if (UseSyncIf = 1) generate
    P111: process(NRES, CLK)                                          -- NAGSERR
    begin
      if (NRES = '0') then
        NAGSERR <= '1';
      elsif (rising_edge(CLK)) then
        if (NWRADR244 = '0') then
          NAGSERR <= '1';
        else
          if (SENSEND = '1' and Q.MB1STATE = sWaitTimeOut and aINIT = '1') then
            if (COKS = '0') then
              NAGSERR <= '0';
            end if;
          end if;
          if ((GETSENSr = '1' and AGSMIN = '0') or
              (aGETSENS0 = '1' and aAUTOGETSENS = '0' and AGSMIN = '0' and WRADR244r = '0')
              or
              (aGETSENS1 = '1' and aAUTOGETSENS = '0' and AGSMIN = '0' and WRADR244r = '0')
              or
              (aREG = '1' and REGVER = '1' and aAUTOGETSENS = '0' and AGSMIN = '0' and
               WRADR244r = '0')) then
            if ((Q.MB1STATE = sIdle and SLALLr(1) = '0') or
                Q.MB1STATE = sWaitTimeOut) then
              NAGSERR <= '0';
            end if;
          end if;
          if (aAUTOGETSENS = '1' and NEXTAGS = '1' and AGSMIN = '0' and
              WRADR244r = '0') then
            if (Q.MB1STATE /= sIdle or SLALLr(1) = '0') then
              NAGSERR <= '0';
            end if;
          end if;
        end if;
      end if;
    end process;
  end generate;

  lNWR     : NWR          <= not(WR);
  S101     : STATE0(0)    <= Q.EOT;
  S102     : EOT          <= Q.EOT;
  S104     : aNSENSERR    <= Q.NSENSERR;
--  S105     : STATE0(5)    <= '1';                                      -- UNUSED
             STATE0(5)    <= NDELAYERR;
             STATE0(6)    <= NAGSERR;
  S106     : aNER         <= NER_I;                                 -- STATE0(7)
  S107     : STATE0(1)    <= '1';                                      -- UNUSED
  S108     : SWRAMBANK    <= INSTRUCTION(5);
  lD_MASEL : D_MASEL      <= MAVS when (MAFS = '1') else
                             D.MASEL;
  lD_MAOTHERS : D_MAOTHERS  <= MAVO when (MAFO = '1') else
                               D.MAOTHERS;
  lCDMSEL  : CDMSEL       <= not(MAVS) when (MAFS = '1') else
                             D.CDMSEL when ((   Q.MB1STATE = sCDM
                                             or Q.MB1STATE = sCDM2)
                                            and ENCLK_PHASE_0 = '1') else
                             Q.CDMSEL;
  lCDMOTHERS : CDMOTHERS  <= not(MAVO) when (MAFO = '1') else
                             D.CDMOTHERS when ((   Q.MB1STATE = sCDM
                                                or Q.MB1STATE = sCDM2)
                                               and ENCLK_PHASE_0 = '1') else
                             Q.CDMOTHERS;
  lENCLK_MA : ENCLK_MA    <= ENCLK_PHASE_0 or ENCLK_PHASE_1;
  lPHASE   : PHASE        <= Q.PHASE;
  lRESERVE : RESERVE      <= Q_RESERVE;
  lINIT    : INIT         <= aINIT;
  S112     : DISCHECKREGC <= DISCHECK or SSISEL;
  S113     : NER_O        <= aNREGERR and Q.NSENSERR and NAGSERR and NDELAYERR and NRES;
  S114     : BANKSELS     <= BANKSELSi xor SWRAMBANK when (BankCount = 2 and SINGLEBANK = '0') else
                             FRAME_I;
  S115a    : FRAME        <= FRAME_I;
  S117     : VALIDSENS    <= VALIDSENS1 when
                             ((BANKSELSi xor SWRAMBANK) = '0' or BankCount = 1 or SINGLEBANK = '1') else
                             VALIDSENS2;
  S119     : FREQS        <= FREQ(3 downto 0);
  S120     : CDMTIMEOUT   <= '1' when (Q.CDMTIMEOUTCOUNT = "0000") else
                             '0';
  lNWRADR244_CE: NWRADR244_CE <= '1' when (    BSEL(1)='1'
                                           and NADR244='0'
                                           and (TE='0' or UseSyncIf=0)) else
                                 '0';
  lNWRADR244: icgo
    port map (
      C  => NWR,
      CE => NWRADR244_CE,
      GC => NWRADR244
    );
  S138     : CDSSELl      <= CDSSELl1 when ((BANKSELSi xor SWRAMBANK) = '0' or BankCount = 1 or SINGLEBANK = '1') else
                             CDSSELl2;
  S138b    : CDSl         <= CDSl1 when ((BANKSELSi xor SWRAMBANK) = '0' or BankCount = 1 or SINGLEBANK = '1') else
                             CDSl2;
--  S139     : aNWDERR      <= '0' when (NAGSERR = '0' or NDELAYERR = '0') else
--                             '1';

  S142   : NEXTAGS     <= '0' when (AGSINFINITE = '1' or ClkdivAgsLen = 0) else
                          '0' when (AGSMIN = '1' and Q.MB1STATE=sWaitTimeOut) else
                          SLALLr(1) when (AGSMIN = '1') else
                          '1' when (not(((FREQAGS(7) = '0' or ClkDivAgsLen < 8)
                                         and CLKDIVAGSPD < 19) or
                                        ((FREQAGS(7) = '1' and ClkDivAgsLen = 8)
                                         and CLKDIVAGSPD < 624)) and
                                    not(CLKDIVAGS < unsigned(FREQAGS(6 downto 0))))
                          else
                          '0';
  S143   : AGSMIN      <= '1' when (FREQAGS = "01111100") else
                          '0';
  S144   : AGSINFINITE <= '1' when (FREQAGS(7 downto 2) = "011111" and AGSMIN = '0') else
                          '0';
  S145   : MANUC       <= '1' when (Q.MB1STATE = sRegAB or
                                    (FRAME_I = '1' and PROCREG = '1')) else
                          '0';
  G101_8 : if (BusWidth = 8) generate
    S120_8 : NADR241   <= '0' when (ADR(3 downto 0) = "0001" and SEL1 = '1') else
                          '1';
    lNWRADR241_CE_1_8: NWRADR241_CE_1 <= '1' when (    BSEL(2)='1'
                                                   and NADR241='0'
                                                   and ((BANKSELSi xor SWRAMBANK)='0' or BankCount = 1 or SINGLEBANK = '1')
                                                   and (TE='0' or UseSyncIf=0)) else
                                         '0';
    lNWRADR241_1_8: icgo
      port map (
        C  => NWR,
        CE => NWRADR241_CE_1,
        GC => NWRADR241_1
      );
    lNWRADR241_CE_2_8: NWRADR241_CE_2 <= '1' when (    BSEL(2)='1'
                                                   and NADR241='0'
                                                   and ((BANKSELSi xor SWRAMBANK)='1' and BankCount = 2 and SINGLEBANK = '0')
                                                   and (TE='0' or UseSyncIf=0)) else
                                         '0';
    lNWRADR241_2_8: icgo
      port map (
        C  => NWR,
        CE => NWRADR241_CE_2,
        GC => NWRADR241_2
      );
    S122_8 : NADR242   <= '0' when (ADR(3 downto 0) = "0010" and SEL1 = '1') else
                          '1';
    lNWRADR242_CE_1_8: NWRADR242_CE_1 <= '1' when (    BSEL(3)='1'
                                                   and NADR242='0'
                                                   and ((BANKSELSi xor SWRAMBANK)='0' or BankCount = 1 or SINGLEBANK = '1')
                                                   and (TE='0' or UseSyncIf=0)) else
                                         '0';
    lNWRADR242_1_8: icgo
      port map (
        C  => NWR,
        CE => NWRADR242_CE_1,
        GC => NWRADR242_1
      );
    lNWRADR242_CE_2_8: NWRADR242_CE_2 <= '1' when (    BSEL(3)='1'
                                                   and NADR242='0'
                                                   and ((BANKSELSi xor SWRAMBANK)='1' and BankCount = 2 and SINGLEBANK = '0')
                                                   and (TE='0' or UseSyncIf=0)) else
                                         '0';
    lNWRADR242_2_8: icgo
      port map (
        C  => NWR,
        CE => NWRADR242_CE_2,
        GC => NWRADR242_2
      );
    S124_8 : NADR244   <= '0' when (ADR(3 downto 0) = "0100" and SEL1 = '1') else
                          '1';
    S125_8 : NADR245   <= '0' when (ADR(3 downto 0) = "0101" and SEL1 = '1') else
                          '1';
    S126_8 : NWRADR245 <= '0' when (WR = '1' and BSEL(2) = '1' and NADR245 = '0') else
                          '1';
  end generate;
  G101_16 : if (BusWidth = 16) generate
    S120_16 : NADR241   <= '0' when (ADR(3 downto 1) = "000" and SEL1 = '1') else
                           '1';
    lNWRADR241_CE_1_16: NWRADR241_CE_1 <= '1' when (    BSEL(2)='1'
                                                    and NADR241='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='0' or BankCount = 1 or SINGLEBANK = '1')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR241_1_16: icgo
      port map (
        C  => NWR,
        CE => NWRADR241_CE_1,
        GC => NWRADR241_1
      );
    lNWRADR241_CE_2_16: NWRADR241_CE_2 <= '1' when (    BSEL(2)='1'
                                                    and NADR241='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='1' and BankCount = 2 and SINGLEBANK = '0')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR241_2_16: icgo
      port map (
        C  => NWR,
        CE => NWRADR241_CE_2,
        GC => NWRADR241_2
      );
    S122_16 : NADR242   <= '0' when (ADR(3 downto 1) = "001" and SEL1 = '1') else
                           '1';
    lNWRADR242_CE_1_16: NWRADR242_CE_1 <= '1' when (    BSEL(3)='1'
                                                    and NADR242='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='0' or BankCount = 1 or SINGLEBANK = '1')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR242_1_16: icgo
      port map (
        C  => NWR,
        CE => NWRADR242_CE_1,
        GC => NWRADR242_1
      );
    lNWRADR242_CE_2_16: NWRADR242_CE_2 <= '1' when (    BSEL(3)='1'
                                                    and NADR242='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='1' and BankCount = 2 and SINGLEBANK = '0')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR242_2_16: icgo
      port map (
        C  => NWR,
        CE => NWRADR242_CE_2,
        GC => NWRADR242_2
      );
    S124_16 : NADR244   <= '0' when (ADR(3 downto 1) = "010" and SEL1 = '1') else
                           '1';
    S125_16 : NADR245   <= '0' when (ADR(3 downto 1) = "010" and SEL1 = '1') else
                           '1';
    S126_16 : NWRADR245 <= '0' when (WR = '1' and BSEL(2) = '1' and NADR245 = '0') else
                           '1';
  end generate;
  G101_32 : if (BusWidth = 32) generate
    S120_32 : NADR241   <= '0' when (ADR(3 downto 2) = "00" and SEL1 = '1') else
                           '1';
    lNWRADR241_CE_1_32: NWRADR241_CE_1 <= '1' when (    BSEL(2)='1'
                                                    and NADR241='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='0' or BankCount = 1 or SINGLEBANK = '1')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR241_1_32: icgo
      port map (
        C  => NWR,
        CE => NWRADR241_CE_1,
        GC => NWRADR241_1
      );
    lNWRADR241_CE_2_32: NWRADR241_CE_2 <= '1' when (    BSEL(2)='1'
                                                    and NADR241='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='1' and BankCount = 2 and SINGLEBANK = '0')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR241_2_32: icgo
      port map (
        C  => NWR,
        CE => NWRADR241_CE_2,
        GC => NWRADR241_2
      );
    S122_32 : NADR242   <= '0' when (ADR(3 downto 2) = "00" and SEL1 = '1') else
                           '1';
    lNWRADR242_CE_1_32: NWRADR242_CE_1 <= '1' when (    BSEL(3)='1'
                                                    and NADR242='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='0' or BankCount = 1 or SINGLEBANK = '1')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR242_1_32: icgo
      port map (
        C  => NWR,
        CE => NWRADR242_CE_1,
        GC => NWRADR242_1
      );
    lNWRADR242_CE_2_32: NWRADR242_CE_2 <= '1' when (    BSEL(3)='1'
                                                    and NADR242='0'
                                                    and ((BANKSELSi xor SWRAMBANK)='1' and BankCount = 2 and SINGLEBANK = '0')
                                                    and (TE='0' or UseSyncIf=0)) else
                                          '0';
    lNWRADR242_2_32: icgo
      port map (
        C  => NWR,
        CE => NWRADR242_CE_2,
        GC => NWRADR242_2
      );
    S124_32 : NADR244   <= '0' when (ADR(3 downto 2) = "01" and SEL1 = '1') else
                           '1';
    S125_32 : NADR245   <= '0' when (ADR(3 downto 2) = "01" and SEL1 = '1') else
                           '1';
    S126_16 : NWRADR245 <= '0' when (WR = '1' and BSEL(2) = '1' and NADR245 = '0') else
                           '1';
  end generate;
  ----------------------------------------------------------------------------
  lRDATA1: process (ADR, STATE0, STATE1, STATE2, CDMTIMEOUT, CDSSELl, REGBYTES,
                    MAVO, MAFO, MAVS, MAFS, Q_RESERVE, SWBANKFAILS, INSTRUCTION, STATECH1, STATECH2) is
      variable vRDATA0 : std_logic_vector(7 downto 0);
    variable vRDATA1   : std_logic_vector(7 downto 0);
    variable vRDATA2   : std_logic_vector(7 downto 0);
    variable vRDATA3   : std_logic_vector(7 downto 0);
  begin
    case ADR(3 downto 2) is
      when "00" =>
        vRDATA0 := STATE0;
        vRDATA1 := STATE1;
        vRDATA2 := STATE2;
        vRDATA3 := CDMTIMEOUT & CDSSELl & REGBYTES;
      when "01" =>
        vRDATA0 := INSTRUCTION;
        vRDATA1 := MAVO & MAFO & MAVS & MAFS & Q_RESERVE;
        vRDATA2 := "00000000";
        vRDATA3 := "00000000";
      when "10" =>
        vRDATA0 := STATECH1;
        vRDATA1 := STATECH2;
        vRDATA2 := "00000000";
        vRDATA3 := "0000000" & SWBANKFAILS;
      when others =>
        vRDATA0 := "00000000";
        vRDATA1 := "00000000";
        vRDATA2 := "00000000";
        vRDATA3 := "00000000";
    end case;
    case BusWidth is
      when 8 =>
        case ADR(1 downto 0) is
          when "00" => RDATA1   <= vRDATA0;
          when "01" => RDATA1   <= vRDATA1;
          when "10" => RDATA1   <= vRDATA2;
          when others => RDATA1 <= vRDATA3;
        end case;
      when 16 =>
        case ADR(1) is
          when '0' => RDATA1    <= vRDATA1 & vRDATA0;
          when others => RDATA1 <= vRDATA3 & vRDATA2;
        end case;
      when others =>
        RDATA1 <= vRDATA3 & vRDATA2 & vRDATA1 & vRDATA0;
    end case;
  end process lRDATA1;

  lSTATE12: process (VALIDSENS) is
  begin
    STATE1 <= "00000000";
    STATE2 <= "00000000";
    for i in 1 to SLaves loop
      if (i < 5) then
        STATE1(2*i-1 downto 2*i-2) <= VALIDSENS(i) & '0';
      else
        STATE2(2*i-9 downto 2*i-10) <= VALIDSENS(i) & '0';
      end if;
    end loop;
  end process lSTATE12;

  G112 : if (SLaves >= 1) generate

    G112_1 : if (UseSyncIf = 0) generate
      P110_1: process(NRES, NWRADR241_1, TE, CLK)  -- VALIDSENS1
      begin
        if (NRES = '0' or (NWRADR241_1 = '0' and TE = '0')) then
          VALIDSENS1(1 to minimum(4, Slaves)) <=
                                                 ZeroVector(1 to minimum(4, Slaves));
        elsif (rising_edge(CLK)) then
          if (SENSEND = '1') then
            if ((BANKSELSi xor SWRAMBANK) = '1' or BankCount = 1 or SINGLEBANK = '1') then
              VALIDSENS1(1 to minimum(4, Slaves)) <=
                                                     VALIDS(1 to minimum(4, Slaves));
            end if;
          end if;
        end if;
      end process;
      G124_1 : if (BankCount = 2) generate
        P112_1: process(NRES, NWRADR241_2, TE, CLK) --VALIDSENS2
        begin
          if (NRES = '0' or (NWRADR241_2 = '0' and TE = '0')) then
            VALIDSENS2(1 to minimum(4, Slaves)) <=
                                                   ZeroVector(1 to minimum(4, Slaves));
          elsif (rising_edge(CLK)) then
            if (SENSEND = '1') then
              if ((BANKSELSi xor SWRAMBANK) = '0' and SINGLEBANK = '0') then
                VALIDSENS2(1 to minimum(4, Slaves)) <=
                                                       VALIDS(1 to minimum(4, Slaves));
              end if;
            end if;
          end if;
        end process;
      end generate;
    end generate;

    G112_0 : if (UseSyncIf = 1) generate
      P110_0: process(NRES, CLK)                                  -- VALIDSENS1L
      begin
        if (NRES = '0') then
          VALIDSENS1(1 to minimum(4, Slaves)) <=
                                                 ZeroVector(1 to minimum(4, Slaves));
        elsif (rising_edge(CLK)) then
          if (NWRADR241_1 = '0') then
            VALIDSENS1(1 to minimum(4, Slaves)) <=
                                                   ZeroVector(1 to minimum(4, Slaves));
          elsif (SENSEND = '1') then
            if ((BANKSELSi xor SWRAMBANK) = '1' or BankCount = 1 or SINGLEBANK = '1') then
              VALIDSENS1(1 to minimum(4, Slaves)) <=
                                                     VALIDS(1 to minimum(4, Slaves));
            end if;
          end if;
        end if;
      end process;
      G124_0 : if (BankCount = 2) generate
        P112_0: process(NRES, CLK)                                  --VALIDSENS2
        begin
          if (NRES = '0') then
            VALIDSENS2(1 to minimum(4, Slaves)) <=
                                                   ZeroVector(1 to minimum(4, Slaves));
          elsif (rising_edge(CLK)) then
            if (NWRADR241_2 = '0') then
              VALIDSENS2(1 to minimum(4, Slaves)) <=
                                                     ZeroVector(1 to minimum(4, Slaves));
            elsif (SENSEND = '1') then
              if ((BANKSELSi xor SWRAMBANK) = '0' and SINGLEBANK = '0') then
                VALIDSENS2(1 to minimum(4, Slaves)) <=
                                                       VALIDS(1 to minimum(4, Slaves));
              end if;
            end if;
          end if;
        end process;
      end generate;
    end generate;

  end generate;

  G113 : if (SLaves >= 5) generate

    G112_1 : if (UseSyncIf = 0) generate
      P114_1: process(NRES, NWRADR242_1, TE, CLK)  -- VALIDSENS1
      begin
        if (NRES = '0' or (NWRADR242_1 = '0' and TE = '0')) then
          VALIDSENS1(5 to Slaves) <= ZeroVector(5 to Slaves);
        elsif (rising_edge(CLK)) then
          if (SENSEND = '1') then
            if ((BANKSELSi xor SWRAMBANK) = '1' or BankCount = 1 or SINGLEBANK = '1') then
              VALIDSENS1(5 to Slaves) <= VALIDS(5 to Slaves);
            end if;
          end if;
        end if;
      end process;
      G125_1 : if (BankCount = 2) generate
        P116_1: process(NRES, NWRADR242_2, TE, CLK) --VALIDSENS2
        begin
          if (NRES = '0' or (NWRADR242_2 = '0' and TE = '0')) then
            VALIDSENS2(5 to Slaves) <= ZeroVector(5 to Slaves);
          elsif (rising_edge(CLK)) then
            if (SENSEND = '1') then
              if ((BANKSELSi xor SWRAMBANK) = '0' and SINGLEBANK = '0') then
                VALIDSENS2(5 to Slaves) <= VALIDS(5 to Slaves);
              end if;
            end if;
          end if;
        end process;
      end generate;
    end generate;

    G112_0 : if (UseSyncIf = 1) generate
      P114_0: process(NRES, CLK)                                  -- VALIDSENS1H
      begin
        if (NRES = '0') then
          VALIDSENS1(5 to Slaves) <= ZeroVector(5 to Slaves);
        elsif (rising_edge(CLK)) then
          if (NWRADR242_1 = '0') then
            VALIDSENS1(5 to Slaves) <= ZeroVector(5 to Slaves);
          elsif (SENSEND = '1') then
            if ((BANKSELSi xor SWRAMBANK) = '1' or BankCount = 1 or SINGLEBANK = '1') then
              VALIDSENS1(5 to Slaves) <= VALIDS(5 to Slaves);
            end if;
          end if;
        end if;
      end process;
      G125_1 : if (BankCount = 2) generate
        P116_0: process(NRES, CLK)                                  --VALIDSENS2
        begin
          if (NRES = '0') then
            VALIDSENS2(5 to Slaves) <= ZeroVector(5 to Slaves);
          elsif (rising_edge(CLK)) then
            if (NWRADR242_2 = '0') then
              VALIDSENS2(5 to Slaves) <= ZeroVector(5 to Slaves);
            elsif (SENSEND = '1') then
              if ((BANKSELSi xor SWRAMBANK) = '0' and SINGLEBANK = '0') then
                VALIDSENS2(5 to Slaves) <= VALIDS(5 to Slaves);
              end if;
            end if;
          end if;
        end process;
      end generate;
    end generate;

  end generate;

  lSTATECH: process (CDSl, SL) is
  begin
    STATECH1 <= "01010101";
    STATECH2 <= "01010101";
    for i in 1 to Channels loop
      if (i < 5) then
        STATECH1(2*i-1 downto 2*i-2) <= CDSl(i) & SL(i);
      else
        STATECH2(2*i-9 downto 2*i-10) <= CDSl(i) & SL(i);
      end if;
    end loop;
  end process lSTATECH;

end syn;
