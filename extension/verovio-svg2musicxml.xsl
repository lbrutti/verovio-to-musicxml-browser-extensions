<?xml version="1.0" encoding="UTF-8"?>
<!--
  verovio-svg2musicxml.xsl  (XSLT 3.0 — Saxon-HE 10+ / SaxonC / SaxonJS)

  Converts an SVG page engraved by Verovio back into MusicXML 4.0 (partwise).
  Everything is recovered from the engraving itself: SMuFL glyph codes on <use>,
  Verovio class names on <g>, and geometry (staff lines, translate(), stems, beams).

  Run on a well-formed SVG:
      java -jar saxon-he.jar -s:page.svg -xsl:verovio-svg2musicxml.xsl -o:out.musicxml

  Run on SVG copied out of a browser (HTML entities like &nbsp; → not valid XML):
      java -jar saxon-he.jar -it -xsl:verovio-svg2musicxml.xsl href=page.svg -o:out.musicxml

  Params: divisions (default 480), part-name (default 'Music').

  Supported: clefs (G/F/C, 8va/8vb), key + time signatures (incl. changes), notes, chords,
  rests, measure rests, dots, flags, beams, tuplets (incl. N:M), grace notes, accidentals
  with measure carry and key signature, ties & slurs (geometric), fermatas, chord symbols
  (with offsets for symbols between notes), tempo/metronome marks, text directions,
  rehearsal marks, dynamics, barline styles & repeats, system breaks, title/composer/rights,
  multiple staves (one part per staff) and multiple layers (voices).
-->
<xsl:stylesheet version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:xlink="http://www.w3.org/1999/xlink"
  xmlns:map="http://www.w3.org/2005/xpath-functions/map"
  xmlns:math="http://www.w3.org/2005/xpath-functions/math"
  xmlns:v="urn:verovio-svg2musicxml"
  xpath-default-namespace="http://www.w3.org/2000/svg"
  exclude-result-prefixes="#all">

  <xsl:output method="xml" indent="yes" encoding="UTF-8"
    doctype-public="-//Recordare//DTD MusicXML 4.0 Partwise//EN"
    doctype-system="http://www.musicxml.org/dtds/partwise.dtd"/>

  <xsl:param name="href" as="xs:string?" select="()"/>
  <xsl:param name="divisions" as="xs:integer" select="480"/>
  <xsl:param name="part-name" as="xs:string" select="'Music'"/>

  <xsl:key name="cls" match="*[@class]" use="tokenize(@class)"/>

  <!-- ================================================================ -->
  <!-- Entry points                                                     -->
  <!-- ================================================================ -->

  <!-- -it mode: read as text, repair HTML entities, then parse -->
  <xsl:template name="xsl:initial-template">
    <xsl:variable name="raw" select="unparsed-text($href)"/>
    <xsl:variable name="fixed" select="
      replace(replace(replace(replace(replace(replace($raw,
        '&amp;nbsp;', '&amp;#160;'),
        '&amp;copy;', '&amp;#169;'),
        '&amp;ndash;', '&amp;#8211;'),
        '&amp;mdash;', '&amp;#8212;'),
        '&amp;thinsp;', '&amp;#8201;'),
        '&amp;hellip;', '&amp;#8230;')"/>
    <xsl:apply-templates select="parse-xml($fixed)"/>
  </xsl:template>

  <xsl:template match="/">
    <xsl:variable name="measures" select="key('cls', 'measure')[self::g]"/>
    <xsl:variable name="nStaves" select="max(($measures ! count(g[v:has(., 'staff')]), 1))"/>

    <!-- control elements (harm, dir, tempo, dynam, fermata …) placed onto events -->
    <xsl:variable name="controls" as="map(*)*"
      select="$measures/g[v:is-control(.)] ! v:place-control(.)"/>
    <!-- ties and slurs resolved to start/stop notes -->
    <xsl:variable name="links" as="map(*)*"
      select="$measures//g[v:has(., 'tie') or v:has(., 'slur')] ! v:resolve-link(.)"/>

    <xsl:variable name="head" select="v:page-texts(key('cls', 'pgHead'))"/>
    <xsl:variable name="title" select="(sort($head[?anchor = 'middle'][?text != ''], (), function($t) { -$t?size }))[1]?text"/>
    <xsl:variable name="composer" select="string-join(distinct-values($head[?anchor = 'end'][?text != '']?text), ', ')"/>
    <xsl:variable name="lyricist" select="string-join(distinct-values($head[?anchor = 'start'][?text != '']?text), ', ')"/>
    <xsl:variable name="rights" select="string-join(distinct-values(v:page-texts(key('cls', 'pgFoot'))[?text != '']?text), ' ')"/>

    <score-partwise version="4.0">
      <xsl:if test="$title">
        <work><work-title><xsl:value-of select="$title"/></work-title></work>
      </xsl:if>
      <identification>
        <xsl:if test="$composer != ''"><creator type="composer"><xsl:value-of select="$composer"/></creator></xsl:if>
        <xsl:if test="$lyricist != ''"><creator type="lyricist"><xsl:value-of select="$lyricist"/></creator></xsl:if>
        <xsl:if test="$rights != ''"><rights><xsl:value-of select="$rights"/></rights></xsl:if>
        <encoding>
          <software>verovio-svg2musicxml.xsl</software>
          <encoding-date><xsl:value-of select="format-date(current-date(), '[Y0001]-[M01]-[D01]')"/></encoding-date>
        </encoding>
        <xsl:if test="normalize-space((//desc)[1])">
          <source><xsl:value-of select="normalize-space((//desc)[1])"/></source>
        </xsl:if>
      </identification>
      <xsl:if test="$title">
        <credit page="1">
          <credit-type>title</credit-type>
          <credit-words justify="center" valign="top" font-size="24"><xsl:value-of select="$title"/></credit-words>
        </credit>
      </xsl:if>
      <xsl:if test="$composer != ''">
        <credit page="1">
          <credit-type>composer</credit-type>
          <credit-words justify="right" valign="top"><xsl:value-of select="$composer"/></credit-words>
        </credit>
      </xsl:if>
      <part-list>
        <xsl:for-each select="1 to $nStaves">
          <score-part id="P{.}">
            <part-name><xsl:value-of select="if ($nStaves = 1) then $part-name else concat($part-name, ' ', .)"/></part-name>
          </score-part>
        </xsl:for-each>
      </part-list>
      <xsl:for-each select="1 to $nStaves">
        <xsl:variable name="p" select="."/>
        <part id="P{$p}">
          <xsl:for-each select="$measures">
            <xsl:call-template name="measure">
              <xsl:with-param name="m" select="."/>
              <xsl:with-param name="n" select="position()"/>
              <xsl:with-param name="p" select="$p"/>
              <xsl:with-param name="controls" select="$controls" tunnel="yes"/>
              <xsl:with-param name="links" select="$links" tunnel="yes"/>
            </xsl:call-template>
          </xsl:for-each>
        </part>
      </xsl:for-each>
    </score-partwise>
  </xsl:template>

  <!-- ================================================================ -->
  <!-- Measure                                                          -->
  <!-- ================================================================ -->

  <xsl:template name="measure">
    <xsl:param name="m" as="element()"/>
    <xsl:param name="n" as="xs:integer"/>
    <xsl:param name="p" as="xs:integer"/>

    <xsl:variable name="staff" select="$m/g[v:has(., 'staff')][$p]"/>
    <xsl:variable name="prevMeasure" select="$m/preceding::g[v:has(., 'measure')][1]"/>
    <xsl:variable name="state" select="v:state($m, $p)"/>
    <xsl:variable name="prevState" select="if ($prevMeasure) then v:state($prevMeasure, $p) else ()"/>
    <xsl:variable name="mdur" select="v:mdur($state?meter)"/>
    <xsl:variable name="bars" select="v:barlines($m)"/>

    <measure number="{$n}">
      <xsl:if test="$n gt 1 and not($m/preceding-sibling::g[v:has(., 'measure')])">
        <print new-system="yes"/>
      </xsl:if>

      <!-- attributes: first measure or on change -->
      <xsl:variable name="keyChanged" select="empty($prevState) or $prevState?fifths ne $state?fifths"/>
      <xsl:variable name="timeChanged" select="empty($prevState) or not(deep-equal($prevState?meter, $state?meter))"/>
      <xsl:variable name="clefChanged" select="empty($prevState) or not(deep-equal(v:clef-key($prevState?clef), v:clef-key($state?clef)))"/>
      <xsl:if test="$keyChanged or $timeChanged or $clefChanged">
        <attributes>
          <xsl:if test="empty($prevState)"><divisions><xsl:value-of select="$divisions"/></divisions></xsl:if>
          <xsl:if test="$keyChanged"><key><fifths><xsl:value-of select="$state?fifths"/></fifths></key></xsl:if>
          <xsl:if test="$timeChanged">
            <time>
              <xsl:if test="$state?meter?symbol"><xsl:attribute name="symbol" select="$state?meter?symbol"/></xsl:if>
              <beats><xsl:value-of select="$state?meter?beats"/></beats>
              <beat-type><xsl:value-of select="$state?meter?beatType"/></beat-type>
            </time>
          </xsl:if>
          <xsl:if test="$clefChanged">
            <clef>
              <sign><xsl:value-of select="$state?clef?sign"/></sign>
              <line><xsl:value-of select="$state?clef?line"/></line>
              <xsl:if test="$state?clef?oct ne 0">
                <clef-octave-change><xsl:value-of select="$state?clef?oct"/></clef-octave-change>
              </xsl:if>
            </clef>
          </xsl:if>
        </attributes>
      </xsl:if>

      <xsl:sequence select="$bars[@location = 'left']"/>

      <xsl:variable name="layers" select="$staff/g[v:has(., 'layer')]"/>
      <xsl:choose>
        <xsl:when test="empty($layers) or empty($layers//g[v:is-event(.)])">
          <note><rest measure="yes"/><duration><xsl:value-of select="$mdur"/></duration><voice>1</voice></note>
        </xsl:when>
        <xsl:otherwise>
          <xsl:for-each select="$layers">
            <xsl:variable name="voice" select="position()"/>
            <xsl:variable name="tab" select="v:table(., $mdur)"/>
            <xsl:for-each select="$tab">
              <xsl:call-template name="event">
                <xsl:with-param name="ev" select="?ev"/>
                <xsl:with-param name="dur" select="?dur"/>
                <xsl:with-param name="voice" select="$voice"/>
                <xsl:with-param name="p" select="$p"/>
                <xsl:with-param name="state" select="$state"/>
              </xsl:call-template>
            </xsl:for-each>
            <xsl:if test="position() ne last()">
              <backup><duration><xsl:value-of select="sum($tab?dur)"/></duration></backup>
            </xsl:if>
          </xsl:for-each>
        </xsl:otherwise>
      </xsl:choose>

      <xsl:sequence select="$bars[@location = 'right']"/>
    </measure>
  </xsl:template>

  <!-- ================================================================ -->
  <!-- Events (note / chord / rest / mRest)                             -->
  <!-- ================================================================ -->

  <xsl:template name="event">
    <xsl:param name="ev" as="element()"/>
    <xsl:param name="dur" as="xs:integer"/>
    <xsl:param name="voice" as="xs:integer"/>
    <xsl:param name="p" as="xs:integer"/>
    <xsl:param name="state" as="map(*)"/>
    <xsl:param name="controls" as="map(*)*" tunnel="yes"/>
    <xsl:param name="links" as="map(*)*" tunnel="yes"/>

    <xsl:variable name="gid" select="generate-id($ev)"/>

    <!-- harmonies / directions anchored on this event -->
    <xsl:for-each select="$controls[?target = $gid][not(v:has(?el, 'fermata'))]">
      <xsl:call-template name="control"><xsl:with-param name="c" select="."/></xsl:call-template>
    </xsl:for-each>

    <xsl:variable name="fermata" select="$controls[?target = $gid][v:has(?el, 'fermata')]"/>

    <xsl:choose>
      <!-- whole-measure rest -->
      <xsl:when test="v:has($ev, 'mRest') or v:has($ev, 'multiRest')">
        <note>
          <rest measure="yes"/>
          <duration><xsl:value-of select="$dur"/></duration>
          <voice><xsl:value-of select="$voice"/></voice>
          <xsl:if test="exists($fermata)"><notations><xsl:sequence select="$fermata ! v:fermata(?el)"/></notations></xsl:if>
        </note>
      </xsl:when>

      <!-- rest -->
      <xsl:when test="v:has($ev, 'rest')">
        <note>
          <rest/>
          <duration><xsl:value-of select="$dur"/></duration>
          <voice><xsl:value-of select="$voice"/></voice>
          <type><xsl:value-of select="v:type($ev)"/></type>
          <xsl:for-each select="1 to v:dots($ev)"><dot/></xsl:for-each>
          <xsl:call-template name="time-mod"><xsl:with-param name="ev" select="$ev"/></xsl:call-template>
          <xsl:variable name="tup" select="v:tuplet-notation($ev)"/>
          <xsl:if test="exists($fermata) or exists($tup)">
            <notations><xsl:sequence select="$tup, $fermata ! v:fermata(?el)"/></notations>
          </xsl:if>
        </note>
      </xsl:when>

      <!-- note or chord -->
      <xsl:otherwise>
        <xsl:variable name="grace" select="v:is-grace($ev)"/>
        <xsl:variable name="stem" select="v:stem-dir($ev)"/>
        <xsl:variable name="beam" select="v:beam-pos($ev)"/>
        <xsl:for-each select="v:heads($ev)">
          <xsl:variable name="h" select="."/>
          <xsl:variable name="first" select="position() = 1"/>
          <xsl:variable name="d" select="v:diat($h, $p)"/>
          <xsl:variable name="step" select="substring('CDEFGAB', ($d mod 7) + 1, 1)"/>
          <xsl:variable name="alter" select="v:alter($h, $p, $d, $state?fifths)"/>
          <xsl:variable name="acc" select="v:accid-alter($h)"/>
          <xsl:variable name="hid" select="generate-id($h)"/>
          <xsl:variable name="tieStop" select="exists($links[?kind = 'tie'][?stop = $hid])"/>
          <xsl:variable name="tieStart" select="exists($links[?kind = 'tie'][?start = $hid])"/>
          <xsl:variable name="slurs" select="$links[?kind = 'slur'][?start = $hid or ?stop = $hid]"/>
          <xsl:variable name="tup" select="if ($first) then v:tuplet-notation($ev) else ()"/>
          <xsl:variable name="ferm" select="if ($first) then $fermata ! v:fermata(?el) else ()"/>
          <note>
            <xsl:if test="$grace"><grace/></xsl:if>
            <xsl:if test="not($first)"><chord/></xsl:if>
            <pitch>
              <step><xsl:value-of select="$step"/></step>
              <xsl:if test="$alter ne 0"><alter><xsl:value-of select="$alter"/></alter></xsl:if>
              <octave><xsl:value-of select="$d idiv 7"/></octave>
            </pitch>
            <xsl:if test="not($grace)"><duration><xsl:value-of select="$dur"/></duration></xsl:if>
            <xsl:if test="$tieStop"><tie type="stop"/></xsl:if>
            <xsl:if test="$tieStart"><tie type="start"/></xsl:if>
            <voice><xsl:value-of select="$voice"/></voice>
            <type><xsl:value-of select="v:type($ev)"/></type>
            <xsl:for-each select="1 to v:dots($ev)"><dot/></xsl:for-each>
            <xsl:if test="exists($acc)">
              <accidental><xsl:value-of select="v:accid-name($acc)"/></accidental>
            </xsl:if>
            <xsl:call-template name="time-mod"><xsl:with-param name="ev" select="$ev"/></xsl:call-template>
            <xsl:if test="$stem"><stem><xsl:value-of select="$stem"/></stem></xsl:if>
            <xsl:if test="$first and $beam"><beam number="1"><xsl:value-of select="$beam"/></beam></xsl:if>
            <xsl:if test="$tieStop or $tieStart or exists($slurs) or exists($tup) or exists($ferm)">
              <notations>
                <xsl:if test="$tieStop"><tied type="stop"/></xsl:if>
                <xsl:if test="$tieStart"><tied type="start"/></xsl:if>
                <xsl:for-each select="$slurs">
                  <slur type="{if (?stop = $hid) then 'stop' else 'start'}" number="1"/>
                </xsl:for-each>
                <xsl:sequence select="$tup, $ferm"/>
              </notations>
            </xsl:if>
          </note>
        </xsl:for-each>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="time-mod">
    <xsl:param name="ev" as="element()"/>
    <xsl:variable name="r" select="v:tuplet-ratio($ev)"/>
    <xsl:if test="exists($r)">
      <time-modification>
        <actual-notes><xsl:value-of select="$r[1]"/></actual-notes>
        <normal-notes><xsl:value-of select="$r[2]"/></normal-notes>
      </time-modification>
    </xsl:if>
  </xsl:template>

  <!-- ================================================================ -->
  <!-- Controls → <harmony> / <direction>                               -->
  <!-- ================================================================ -->

  <xsl:template name="control">
    <xsl:param name="c" as="map(*)"/>
    <xsl:variable name="el" select="$c?el"/>
    <xsl:variable name="placement" select="if ($c?above) then 'above' else 'below'"/>
    <xsl:variable name="raw" select="v:raw-text($el)"/>
    <xsl:choose>

      <!-- chord symbol -->
      <xsl:when test="v:has($el, 'harm')">
        <xsl:variable name="t" select="replace(v:harm-glyphs($raw), '\s+', '')"/>
        <xsl:variable name="re" select="'^([A-G])(bb|##|b|#)?(.*?)(/([A-G])(bb|##|b|#)?)?$'"/>
        <xsl:choose>
          <xsl:when test="matches($t, $re)">
            <xsl:variable name="suffix" select="replace($t, $re, '$3')"/>
            <harmony print-frame="no">
              <root>
                <root-step><xsl:value-of select="replace($t, $re, '$1')"/></root-step>
                <xsl:if test="replace($t, $re, '$2') != ''">
                  <root-alter><xsl:value-of select="v:alter-of(replace($t, $re, '$2'))"/></root-alter>
                </xsl:if>
              </root>
              <kind text="{$suffix}"><xsl:value-of select="v:kind($suffix)"/></kind>
              <xsl:if test="replace($t, $re, '$5') != ''">
                <bass>
                  <bass-step><xsl:value-of select="replace($t, $re, '$5')"/></bass-step>
                  <xsl:if test="replace($t, $re, '$6') != ''">
                    <bass-alter><xsl:value-of select="v:alter-of(replace($t, $re, '$6'))"/></bass-alter>
                  </xsl:if>
                </bass>
              </xsl:if>
              <xsl:if test="$c?offset ne 0"><offset><xsl:value-of select="$c?offset"/></offset></xsl:if>
            </harmony>
          </xsl:when>
          <xsl:otherwise>
            <direction placement="above">
              <direction-type><words><xsl:value-of select="$t"/></words></direction-type>
              <xsl:if test="$c?offset ne 0"><offset><xsl:value-of select="$c?offset"/></offset></xsl:if>
            </direction>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:when>

      <!-- dynamics -->
      <xsl:when test="v:has($el, 'dynam')">
        <xsl:variable name="t" select="normalize-space(v:dynam-glyphs($raw))"/>
        <direction placement="{$placement}">
          <direction-type>
            <xsl:choose>
              <xsl:when test="$t = ('p','pp','ppp','pppp','ppppp','pppppp','f','ff','fff','ffff','fffff','ffffff',
                                    'mp','mf','sf','sfp','sfpp','fp','rf','rfz','sfz','sffz','fz','n','pf','sfzp')">
                <dynamics><xsl:element name="{$t}"/></dynamics>
              </xsl:when>
              <xsl:when test="matches($t, '^[pmfrszn]+$')">
                <dynamics><other-dynamics><xsl:value-of select="$t"/></other-dynamics></dynamics>
              </xsl:when>
              <xsl:otherwise><words font-style="italic"><xsl:value-of select="$t"/></words></xsl:otherwise>
            </xsl:choose>
          </direction-type>
          <xsl:if test="$c?offset ne 0"><offset><xsl:value-of select="$c?offset"/></offset></xsl:if>
        </direction>
      </xsl:when>

      <!-- tempo (Verovio tempo or any text carrying a metronome mark) -->
      <xsl:when test="v:is-tempo($el)">
        <xsl:variable name="glyphs" select="'&#xECA2;&#xECA3;&#xECA4;&#xECA5;&#xECA6;&#xECA7;&#xECA8;&#xECA9;&#xECAA;&#x2669;&#x266A;'"/>
        <xsl:variable name="words" select="normalize-space(replace(replace($raw, concat('[', $glyphs, '].*$'), '', 's'), '&#160;', ' '))"/>
        <xsl:variable name="unitGlyph" select="replace($raw, concat('^[^', $glyphs, ']*([', $glyphs, ']).*$'), '$1', 's')"/>
        <xsl:variable name="unit" select="
          if (string-length($unitGlyph) ne 1) then 'quarter'
          else if ($unitGlyph = '&#xECA2;') then 'whole'
          else if ($unitGlyph = ('&#xECA3;','&#xECA4;')) then 'half'
          else if ($unitGlyph = ('&#xECA7;','&#xECA8;','&#x266A;')) then 'eighth'
          else if ($unitGlyph = ('&#xECA9;','&#xECAA;')) then '16th'
          else 'quarter'"/>
        <xsl:variable name="dotted" select="contains($raw, '&#xECB7;')"/>
        <xsl:variable name="bpm" select="if (matches($raw, '=\s*\d')) then replace($raw, '^.*?=\s*(\d+(\.\d+)?).*$', '$1', 's') else ''"/>
        <direction placement="above">
          <xsl:if test="$words != ''">
            <direction-type><words font-weight="bold"><xsl:value-of select="$words"/></words></direction-type>
          </xsl:if>
          <xsl:if test="$bpm != ''">
            <direction-type>
              <metronome>
                <beat-unit><xsl:value-of select="$unit"/></beat-unit>
                <xsl:if test="$dotted"><beat-unit-dot/></xsl:if>
                <per-minute><xsl:value-of select="$bpm"/></per-minute>
              </metronome>
            </direction-type>
          </xsl:if>
          <xsl:if test="$c?offset ne 0"><offset><xsl:value-of select="$c?offset"/></offset></xsl:if>
          <xsl:if test="$bpm != ''">
            <xsl:variable name="f" select="map{'whole':4, 'half':2, 'quarter':1, 'eighth':0.5, '16th':0.25}($unit) * (if ($dotted) then 1.5 else 1)"/>
            <sound tempo="{number($bpm) * $f}"/>
          </xsl:if>
        </direction>
      </xsl:when>

      <!-- rehearsal mark -->
      <xsl:when test="v:has($el, 'reh')">
        <direction placement="above">
          <direction-type><rehearsal><xsl:value-of select="normalize-space(replace($raw, '&#160;', ' '))"/></rehearsal></direction-type>
          <xsl:if test="$c?offset ne 0"><offset><xsl:value-of select="$c?offset"/></offset></xsl:if>
        </direction>
      </xsl:when>

      <!-- generic text direction -->
      <xsl:otherwise>
        <direction placement="{$placement}">
          <direction-type>
            <words>
              <xsl:if test="$el//@font-weight = 'bold'"><xsl:attribute name="font-weight">bold</xsl:attribute></xsl:if>
              <xsl:if test="$el//@font-style = 'italic'"><xsl:attribute name="font-style">italic</xsl:attribute></xsl:if>
              <xsl:value-of select="normalize-space(replace($raw, '&#160;', ' '))"/>
            </words>
          </direction-type>
          <xsl:if test="$c?offset ne 0"><offset><xsl:value-of select="$c?offset"/></offset></xsl:if>
        </direction>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- ================================================================ -->
  <!-- Basic helpers                                                    -->
  <!-- ================================================================ -->

  <xsl:function name="v:has" as="xs:boolean">
    <xsl:param name="e" as="element()?"/>
    <xsl:param name="tok" as="xs:string"/>
    <xsl:sequence select="exists($e/@class) and contains-token($e/@class, $tok)"/>
  </xsl:function>

  <!-- SMuFL code point of a <use>, e.g. "E0A4" from "#E0A4-w1m7f9ks" -->
  <xsl:function name="v:glyph" as="xs:string">
    <xsl:param name="u" as="element()?"/>
    <xsl:sequence select="upper-case(substring(substring-after(string(($u/@xlink:href, $u/@href)[1]), '#'), 1, 4))"/>
  </xsl:function>

  <xsl:function name="v:tx" as="xs:double">
    <xsl:param name="u" as="element()?"/>
    <xsl:sequence select="
      if (empty($u)) then 0
      else if ($u/@x) then number($u/@x)
      else if (contains($u/@transform, 'translate')) then number(replace($u/@transform, '^.*translate\(\s*([\-\d.]+)[\s,]+([\-\d.]+).*$', '$1'))
      else 0"/>
  </xsl:function>

  <xsl:function name="v:ty" as="xs:double">
    <xsl:param name="u" as="element()?"/>
    <xsl:sequence select="
      if (empty($u)) then 0
      else if ($u/@y) then number($u/@y)
      else if (contains($u/@transform, 'translate')) then number(replace($u/@transform, '^.*translate\(\s*([\-\d.]+)[\s,]+([\-\d.]+).*$', '$2'))
      else 0"/>
  </xsl:function>

  <xsl:function name="v:scale" as="xs:double">
    <xsl:param name="u" as="element()?"/>
    <xsl:sequence select="if (contains($u/@transform, 'scale')) then number(replace($u/@transform, '^.*scale\(\s*([\d.]+).*$', '$1')) else 1"/>
  </xsl:function>

  <!-- all numbers in a path d / points attribute -->
  <xsl:function name="v:nums" as="xs:double*">
    <xsl:param name="s" as="xs:string?"/>
    <xsl:sequence select="tokenize(normalize-space(replace($s, '[^0-9.\-]+', ' ')), ' ')[. != ''] ! number(.)"/>
  </xsl:function>

  <xsl:function name="v:staff-idx" as="xs:integer">
    <xsl:param name="e" as="element()"/>
    <xsl:variable name="s" select="$e/ancestor-or-self::g[v:has(., 'staff')][1]"/>
    <xsl:sequence select="if ($s) then count($s/preceding-sibling::g[v:has(., 'staff')]) + 1 else 1"/>
  </xsl:function>

  <!-- staff geometry: top line y, half-space unit, horizontal extent -->
  <xsl:function name="v:geom" as="map(*)">
    <xsl:param name="staff" as="element()?"/>
    <xsl:variable name="lines" select="$staff/path"/>
    <xsl:variable name="ys" select="$lines ! v:nums(@d)[2]"/>
    <xsl:variable name="n" select="count($ys)"/>
    <xsl:sequence select="map{
      'top': if ($n) then min($ys) else 0,
      'bottom': if ($n) then max($ys) else 720,
      'unit': if ($n gt 1) then (max($ys) - min($ys)) div (($n - 1) * 2) else 90,
      'x1': if ($n) then v:nums($lines[1]/@d)[1] else 0,
      'x2': if ($n) then v:nums($lines[1]/@d)[3] else 0 }"/>
  </xsl:function>

  <!-- leaf text of a Verovio text group -->
  <xsl:function name="v:raw-text" as="xs:string">
    <xsl:param name="e" as="element()"/>
    <xsl:sequence select="
      if ($e//tspan) then string-join($e//tspan[not(tspan)]/text(), '')
      else string-join($e//text/text(), '')"/>
  </xsl:function>

  <xsl:function name="v:page-texts" as="map(*)*">
    <xsl:param name="g" as="element()*"/>
    <xsl:for-each select="$g/text">
      <xsl:sequence select="map{
        'text': normalize-space(replace(v:raw-text(.), '&#160;', ' ')),
        'anchor': string((.//@text-anchor, 'start')[1]),
        'size': max((.//@font-size ! number(replace(., '[^0-9.]', '')), 0)) }"/>
    </xsl:for-each>
  </xsl:function>

  <!-- ================================================================ -->
  <!-- State: clef, key, meter                                          -->
  <!-- ================================================================ -->

  <!-- node from which "everything before" defines the state of a staff in a measure -->
  <xsl:function name="v:anchor" as="node()">
    <xsl:param name="m" as="element()"/>
    <xsl:param name="p" as="xs:integer"/>
    <xsl:variable name="staff" select="$m/g[v:has(., 'staff')][$p]"/>
    <xsl:sequence select="(($staff/g[v:has(., 'layer')])[1], ($m//node())[last()], $m)[1]"/>
  </xsl:function>

  <xsl:function name="v:state" as="map(*)">
    <xsl:param name="m" as="element()"/>
    <xsl:param name="p" as="xs:integer"/>
    <xsl:variable name="a" select="v:anchor($m, $p)"/>
    <xsl:sequence select="map{
      'clef': v:clef-info(v:clef-at($a, $p)),
      'fifths': v:fifths-at($a, $p),
      'meter': v:meter-at($a) }"/>
  </xsl:function>

  <xsl:function name="v:clef-at" as="element()?">
    <xsl:param name="node" as="node()"/>
    <xsl:param name="p" as="xs:integer"/>
    <xsl:sequence select="(key('cls', 'clef', root($node))[self::g][. &lt;&lt; $node][v:staff-idx(.) = $p])[last()]"/>
  </xsl:function>

  <xsl:function name="v:clef-info" as="map(*)">
    <xsl:param name="clef" as="element()?"/>
    <xsl:variable name="u" select="($clef//use)[1]"/>
    <xsl:variable name="tab" select="map{
      'E050': ('G', 32, 0), 'E052': ('G', 25, -1), 'E053': ('G', 39, 1),
      'E062': ('F', 24, 0), 'E064': ('F', 17, -1), 'E065': ('F', 31, 1),
      'E05C': ('C', 28, 0), 'E069': ('percussion', 32, 0) }"/>
    <xsl:choose>
      <xsl:when test="empty($u) or not(map:contains($tab, v:glyph($u)))">
        <xsl:sequence select="map{'sign':'G', 'ref':32, 'oct':0, 'off':6, 'line':2}"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:variable name="t" select="$tab(v:glyph($u))"/>
        <xsl:variable name="g" select="v:geom($clef/ancestor::g[v:has(., 'staff')][1])"/>
        <xsl:variable name="off" select="(v:ty($u) - $g?top) div $g?unit"/>
        <xsl:sequence select="map{'sign':$t[1], 'ref':$t[2], 'oct':$t[3], 'off':$off,
                                  'line': xs:integer(round(5 - $off div 2))}"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="v:clef-key" as="item()*">
    <xsl:param name="c" as="map(*)"/>
    <xsl:sequence select="$c?sign, $c?line, $c?oct"/>
  </xsl:function>

  <xsl:function name="v:fifths-at" as="xs:integer">
    <xsl:param name="node" as="node()"/>
    <xsl:param name="p" as="xs:integer"/>
    <xsl:variable name="ks" select="(key('cls', 'keySig', root($node))[self::g][. &lt;&lt; $node][v:staff-idx(.) = $p])[last()]"/>
    <xsl:sequence select="count($ks//use[v:glyph(.) = 'E262']) - count($ks//use[v:glyph(.) = 'E260'])"/>
  </xsl:function>

  <xsl:function name="v:meter-at" as="map(*)">
    <xsl:param name="node" as="node()"/>
    <xsl:variable name="ms" select="(key('cls', 'meterSig', root($node))[self::g][. &lt;&lt; $node])[last()]"/>
    <xsl:variable name="digits" select="('E080','E081','E082','E083','E084','E085','E086','E087','E088','E089')"/>
    <xsl:variable name="uses" select="$ms//use"/>
    <xsl:variable name="du" select="$uses[v:glyph(.) = $digits]"/>
    <xsl:variable name="topY" select="min($du ! v:ty(.))"/>
    <xsl:variable name="botY" select="max($du ! v:ty(.))"/>
    <xsl:variable name="num" select="string-join(sort($du[v:ty(.) = $topY], (), v:tx#1) ! string(index-of($digits, v:glyph(.)) - 1), '')"/>
    <xsl:variable name="den" select="string-join(sort($du[v:ty(.) = $botY], (), v:tx#1) ! string(index-of($digits, v:glyph(.)) - 1), '')"/>
    <xsl:sequence select="
      if (some $u in $uses satisfies v:glyph($u) = 'E08A') then map{'beats':'4', 'beatType':'4', 'symbol':'common'}
      else if (some $u in $uses satisfies v:glyph($u) = 'E08B') then map{'beats':'2', 'beatType':'2', 'symbol':'cut'}
      else if (exists($du) and $topY ne $botY) then map{'beats':$num, 'beatType':$den, 'symbol':()}
      else if (exists($du)) then map{'beats':$num, 'beatType':'4', 'symbol':()}
      else map{'beats':'4', 'beatType':'4', 'symbol':()}"/>
  </xsl:function>

  <xsl:function name="v:mdur" as="xs:integer">
    <xsl:param name="meter" as="map(*)"/>
    <xsl:variable name="b" select="sum(tokenize($meter?beats, '\+') ! number(.))"/>
    <xsl:sequence select="xs:integer(round($b * 4 * $divisions div number($meter?beatType)))"/>
  </xsl:function>

  <!-- ================================================================ -->
  <!-- Pitch                                                            -->
  <!-- ================================================================ -->

  <xsl:function name="v:head-use" as="element()?">
    <xsl:param name="note" as="element()"/>
    <xsl:sequence select="(($note/g[v:has(., 'notehead')]//use), $note/use)[1]"/>
  </xsl:function>

  <!-- diatonic number: octave*7 + step (C4 = 28) -->
  <xsl:function name="v:diat" as="xs:integer">
    <xsl:param name="note" as="element()"/>
    <xsl:param name="p" as="xs:integer"/>
    <xsl:variable name="c" select="v:clef-info(v:clef-at($note, $p))"/>
    <xsl:variable name="g" select="v:geom($note/ancestor::g[v:has(., 'staff')][1])"/>
    <xsl:variable name="off" select="(v:ty(v:head-use($note)) - $g?top) div $g?unit"/>
    <xsl:sequence select="xs:integer(round($c?ref + $c?off - $off))"/>
  </xsl:function>

  <xsl:function name="v:accid-alter" as="xs:integer?">
    <xsl:param name="note" as="element()"/>
    <xsl:variable name="tab" select="map{'E260':-1, 'E261':0, 'E262':1, 'E263':2, 'E264':-2}"/>
    <xsl:sequence select="($note/g[v:has(., 'accid')]//use ! $tab(v:glyph(.)))[1]"/>
  </xsl:function>

  <xsl:function name="v:accid-name" as="xs:string">
    <xsl:param name="a" as="xs:integer"/>
    <xsl:sequence select="map{-2:'flat-flat', -1:'flat', 0:'natural', 1:'sharp', 2:'double-sharp'}($a)"/>
  </xsl:function>

  <!-- explicit accidental > earlier accidental on same line in measure > key signature -->
  <xsl:function name="v:alter" as="xs:integer">
    <xsl:param name="note" as="element()"/>
    <xsl:param name="p" as="xs:integer"/>
    <xsl:param name="d" as="xs:integer"/>
    <xsl:param name="fifths" as="xs:integer"/>
    <xsl:variable name="own" select="v:accid-alter($note)"/>
    <xsl:variable name="m" select="$note/ancestor::g[v:has(., 'measure')][1]"/>
    <xsl:variable name="prev" select="($m//g[v:has(., 'note')][. &lt;&lt; $note][exists(v:accid-alter(.))]
                                          [v:staff-idx(.) = $p][v:diat(., $p) = $d])[last()]"/>
    <xsl:variable name="step" select="substring('CDEFGAB', ($d mod 7) + 1, 1)"/>
    <xsl:variable name="keyAlter" select="
      if ($fifths lt 0 and contains(substring('BEADGCF', 1, -$fifths), $step)) then -1
      else if ($fifths gt 0 and contains(substring('FCGDAEB', 1, $fifths), $step)) then 1
      else 0"/>
    <xsl:sequence select="($own, $prev ! v:accid-alter(.), $keyAlter)[1]"/>
  </xsl:function>

  <!-- ================================================================ -->
  <!-- Rhythm                                                           -->
  <!-- ================================================================ -->

  <xsl:function name="v:is-event" as="xs:boolean">
    <xsl:param name="e" as="element()"/>
    <xsl:sequence select="(v:has($e, 'note') and not($e/ancestor::g[v:has(., 'chord')]))
                          or v:has($e, 'chord') or v:has($e, 'rest')
                          or v:has($e, 'mRest') or v:has($e, 'multiRest')"/>
  </xsl:function>

  <xsl:function name="v:events" as="element()*">
    <xsl:param name="container" as="element()"/>
    <xsl:sequence select="$container//g[v:is-event(.)]"/>
  </xsl:function>

  <xsl:function name="v:heads" as="element()*">
    <xsl:param name="ev" as="element()"/>
    <xsl:sequence select="if (v:has($ev, 'chord')) then $ev//g[v:has(., 'note')] else $ev"/>
  </xsl:function>

  <xsl:function name="v:ev-x" as="xs:double">
    <xsl:param name="ev" as="element()"/>
    <xsl:sequence select="
      if (v:has($ev, 'note') or v:has($ev, 'chord')) then min(v:heads($ev) ! v:tx(v:head-use(.)))
      else v:tx(($ev//use)[1])"/>
  </xsl:function>

  <xsl:function name="v:ev-y" as="xs:double">
    <xsl:param name="ev" as="element()"/>
    <xsl:sequence select="
      if (v:has($ev, 'note') or v:has($ev, 'chord')) then v:ty(v:head-use(v:heads($ev)[1]))
      else v:ty(($ev//use)[1])"/>
  </xsl:function>

  <xsl:function name="v:stem-path" as="element()?">
    <xsl:param name="ev" as="element()"/>
    <xsl:sequence select="($ev/g[v:has(., 'stem')]/path)[1]"/>
  </xsl:function>

  <xsl:function name="v:stem-dir" as="xs:string?">
    <xsl:param name="ev" as="element()"/>
    <xsl:variable name="n" select="v:nums(v:stem-path($ev)/@d)"/>
    <xsl:sequence select="if (count($n) ge 4) then (if ($n[4] lt $n[2]) then 'up' else 'down') else ()"/>
  </xsl:function>

  <xsl:function name="v:is-grace" as="xs:boolean">
    <xsl:param name="ev" as="element()"/>
    <xsl:variable name="clef" select="(key('cls', 'clef', root($ev))//use)[1]"/>
    <xsl:variable name="ref" select="if ($clef) then v:scale($clef) else 1"/>
    <xsl:sequence select="v:scale(v:head-use(v:heads($ev)[1])) lt 0.85 * $ref"/>
  </xsl:function>

  <!-- 0 = breve, 1 = whole, 2 = half, 3 = quarter, 4 = eighth … -->
  <xsl:function name="v:type-idx" as="xs:integer">
    <xsl:param name="ev" as="element()"/>
    <xsl:choose>
      <xsl:when test="v:has($ev, 'rest')">
        <xsl:variable name="i" select="index-of(('E4E2','E4E3','E4E4','E4E5','E4E6','E4E7','E4E8','E4E9','E4EA'), v:glyph(($ev//use)[1]))"/>
        <xsl:sequence select="if (exists($i)) then $i - 1 else 3"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:variable name="head" select="v:glyph(v:head-use(v:heads($ev)[1]))"/>
        <xsl:choose>
          <xsl:when test="$head = ('E0A0', 'E0A1')"><xsl:sequence select="0"/></xsl:when>
          <xsl:when test="$head = ('E0A2', 'E0FA')"><xsl:sequence select="1"/></xsl:when>
          <xsl:when test="$head = ('E0A3', 'E0FB')"><xsl:sequence select="2"/></xsl:when>
          <xsl:otherwise>
            <xsl:variable name="flags" select="('E240','E241','E242','E243','E244','E245','E246','E247','E248','E249')"/>
            <xsl:variable name="fi" select="index-of($flags, v:glyph(($ev/g[v:has(., 'stem')]//g[v:has(., 'flag')]//use)[1]))"/>
            <xsl:variable name="flagLevel" select="if (exists($fi)) then ($fi - 1) idiv 2 + 1 else 0"/>
            <xsl:variable name="beam" select="$ev/ancestor::g[v:has(., 'beam')][1]"/>
            <xsl:variable name="sx" select="v:nums(v:stem-path($ev)/@d)[1]"/>
            <xsl:variable name="beamLevel" select="
              if (empty($beam) or empty($sx)) then 0
              else count($beam/polygon[let $n := v:nums(@points), $xs := $n[position() mod 2 = 1]
                                       return min($xs) - 15 le $sx and max($xs) + 15 ge $sx])"/>
            <xsl:sequence select="3 + max(($flagLevel, $beamLevel))"/>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="v:type" as="xs:string">
    <xsl:param name="ev" as="element()"/>
    <xsl:sequence select="('breve','whole','half','quarter','eighth','16th','32nd','64th','128th')[v:type-idx($ev) + 1]"/>
  </xsl:function>

  <xsl:function name="v:dots" as="xs:integer">
    <xsl:param name="ev" as="element()"/>
    <xsl:sequence select="count(distinct-values($ev/g[v:has(., 'dots')]/(ellipse|circle)/@cx))"/>
  </xsl:function>

  <xsl:function name="v:tuplet-ratio" as="xs:integer*">
    <xsl:param name="ev" as="element()"/>
    <xsl:variable name="t" select="$ev/ancestor::g[v:has(., 'tuplet')][1]"/>
    <xsl:if test="$t">
      <xsl:variable name="codes" select="('E880','E881','E882','E883','E884','E885','E886','E887','E888','E889','E88A')"/>
      <xsl:variable name="s" select="string-join(sort($t/g[v:has(., 'tupletNum')]//use, (), v:tx#1)
                                     ! (let $i := index-of($codes, v:glyph(.)) return if ($i = 11) then ':' else string($i - 1)), '')"/>
      <xsl:variable name="actual" select="if (matches($s, '^\d+')) then xs:integer(replace($s, '^(\d+).*$', '$1')) else 3"/>
      <xsl:variable name="normal" select="
        if (matches($s, ':\d+')) then xs:integer(replace($s, '^.*:(\d+).*$', '$1'))
        else if ($actual = 2) then 3
        else if ($actual = 3) then 2
        else xs:integer(math:pow(2, floor(math:log($actual - 1) div math:log(2))))"
       />
      <xsl:sequence select="$actual, $normal"/>
    </xsl:if>
  </xsl:function>

  <xsl:function name="v:dur" as="xs:integer">
    <xsl:param name="ev" as="element()"/>
    <xsl:param name="mdur" as="xs:integer"/>
    <xsl:choose>
      <xsl:when test="v:has($ev, 'mRest') or v:has($ev, 'multiRest')"><xsl:sequence select="$mdur"/></xsl:when>
      <xsl:when test="(v:has($ev, 'note') or v:has($ev, 'chord')) and v:is-grace($ev)"><xsl:sequence select="0"/></xsl:when>
      <xsl:otherwise>
        <xsl:variable name="i" select="v:type-idx($ev)"/>
        <xsl:variable name="base" select="$divisions * 8 div xs:integer(math:pow(2, $i))"
                     />
        <xsl:variable name="dots" select="v:dots($ev)"/>
        <xsl:variable name="dotted" select="$base * (2 - 1 div xs:integer(math:pow(2, $dots)))"
                     />
        <xsl:variable name="r" select="v:tuplet-ratio($ev)"/>
        <xsl:sequence select="xs:integer(round(if (exists($r)) then $dotted * $r[2] div $r[1] else $dotted))"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <!-- event table of a layer: ev, x, start, dur -->
  <xsl:function name="v:table" as="map(*)*">
    <xsl:param name="layer" as="element()"/>
    <xsl:param name="mdur" as="xs:integer"/>
    <xsl:iterate select="v:events($layer)">
      <xsl:param name="t" select="0" as="xs:integer"/>
      <xsl:variable name="d" select="v:dur(., $mdur)"/>
      <xsl:sequence select="map{'ev': ., 'x': v:ev-x(.), 'start': $t, 'dur': $d}"/>
      <xsl:next-iteration><xsl:with-param name="t" select="$t + $d"/></xsl:next-iteration>
    </xsl:iterate>
  </xsl:function>

  <xsl:function name="v:beam-pos" as="xs:string?">
    <xsl:param name="ev" as="element()"/>
    <xsl:variable name="b" select="$ev/ancestor::g[v:has(., 'beam')][1]"/>
    <xsl:if test="$b">
      <xsl:variable name="evs" select="v:events($b)"/>
      <xsl:sequence select="if ($ev is $evs[1]) then 'begin' else if ($ev is $evs[last()]) then 'end' else 'continue'"/>
    </xsl:if>
  </xsl:function>

  <xsl:function name="v:tuplet-notation" as="element()?">
    <xsl:param name="ev" as="element()"/>
    <xsl:variable name="t" select="$ev/ancestor::g[v:has(., 'tuplet')][1]"/>
    <xsl:if test="$t">
      <xsl:variable name="evs" select="v:events($t)"/>
      <xsl:variable name="bracket" select="if ($t/g[v:has(., 'tupletBracket')]/*) then 'yes' else 'no'"/>
      <xsl:choose>
        <xsl:when test="$ev is $evs[1]"><tuplet type="start" bracket="{$bracket}"/></xsl:when>
        <xsl:when test="$ev is $evs[last()]"><tuplet type="stop"/></xsl:when>
      </xsl:choose>
    </xsl:if>
  </xsl:function>

  <!-- ================================================================ -->
  <!-- Control placement (x position → event + offset)                  -->
  <!-- ================================================================ -->

  <xsl:function name="v:is-tempo" as="xs:boolean">
    <xsl:param name="e" as="element()"/>
    <xsl:sequence select="some $t in tokenize($e/@class) satisfies ends-with($t, 'tempo')
                          or matches(v:raw-text($e), '[&#xECA2;-&#xECAA;&#x2669;&#x266A;]')"/>
  </xsl:function>

  <xsl:function name="v:is-control" as="xs:boolean">
    <xsl:param name="e" as="element()"/>
    <xsl:sequence select="(v:has($e, 'fermata') and exists($e//use))
      or ((v:has($e, 'harm') or v:has($e, 'dir') or v:has($e, 'reh') or v:has($e, 'dynam') or v:is-tempo($e))
          and normalize-space(replace(v:raw-text($e), '&#160;', ' ')) != '')"/>
  </xsl:function>

  <xsl:function name="v:place-control" as="map(*)?">
    <xsl:param name="c" as="element()"/>
    <xsl:variable name="m" select="$c/ancestor::g[v:has(., 'measure')][1]"/>
    <xsl:variable name="isFerm" select="v:has($c, 'fermata')"/>
    <xsl:variable name="cx" select="if ($isFerm) then v:tx(($c//use)[1]) else number(($c//text/@x, $c//tspan/@x, 0)[1])"/>
    <xsl:variable name="cy" select="if ($isFerm) then v:ty(($c//use)[1]) else number(($c//text/@y, $c//tspan/@y, 0)[1])"/>
    <!-- staff closest vertically -->
    <xsl:variable name="staves" select="$m/g[v:has(., 'staff')]"/>
    <xsl:variable name="dist" select="$staves ! (let $g := v:geom(.) return
        if ($cy lt $g?top) then $g?top - $cy else if ($cy gt $g?bottom) then $cy - $g?bottom else 0)"/>
    <xsl:variable name="si" select="(index-of($dist, min($dist)))[1]"/>
    <xsl:variable name="staff" select="$staves[$si]"/>
    <xsl:variable name="layer" select="($staff/g[v:has(., 'layer')])[1]"/>
    <xsl:if test="$layer and exists(v:events($layer))">
      <xsl:variable name="mdur" select="v:mdur(v:meter-at(v:anchor($m, $si)))"/>
      <xsl:variable name="tab" select="v:table($layer, $mdur)"/>
      <xsl:variable name="g" select="v:geom($staff)"/>
      <xsl:choose>
        <xsl:when test="$isFerm">
          <xsl:variable name="d" select="$tab ! abs(?x - $cx)"/>
          <xsl:sequence select="map{'el': $c, 'p': $si, 'target': generate-id($tab[index-of($d, min($d))[1]]?ev),
                                    'offset': 0, 'above': $cy lt $g?top}"/>
        </xsl:when>
        <xsl:otherwise>
          <xsl:variable name="tol" select="25"/>
          <xsl:variable name="k0" select="((1 to count($tab))[let $i := . return $tab[$i]?x le $cx + $tol])[last()]"/>
          <xsl:variable name="k" select="($k0, 1)[1]"/>
          <xsl:variable name="e" select="$tab[$k]"/>
          <xsl:variable name="dx" select="$cx - $e?x"/>
          <xsl:variable name="nextX" select="if ($k lt count($tab)) then $tab[$k + 1]?x else v:measure-end-x($m)"/>
          <xsl:variable name="span" select="if ($k lt count($tab)) then $tab[$k + 1]?start - $e?start else $mdur - $e?start"/>
          <xsl:variable name="q" select="$divisions idiv 2"/>
          <xsl:variable name="off" select="
            if ($dx le $tol or $nextX le $e?x) then 0
            else xs:integer(round(($dx div ($nextX - $e?x)) * $span div $q) * $q)"/>
          <xsl:variable name="moveNext" select="$off ge $span and $k lt count($tab)"/>
          <xsl:sequence select="map{'el': $c, 'p': $si,
              'target': generate-id(if ($moveNext) then $tab[$k + 1]?ev else $e?ev),
              'offset': if ($moveNext) then 0 else min(($off, $span - $q)),
              'above': $cy lt $g?top}"/>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:if>
  </xsl:function>

  <xsl:function name="v:measure-end-x" as="xs:double">
    <xsl:param name="m" as="element()"/>
    <xsl:variable name="bl" select="($m/g[v:has(., 'barLine')]/path)[1]"/>
    <xsl:sequence select="if ($bl) then v:nums($bl/@d)[1] else v:geom(($m/g[v:has(., 'staff')])[1])?x2"/>
  </xsl:function>

  <!-- ================================================================ -->
  <!-- Ties & slurs                                                     -->
  <!-- ================================================================ -->

  <xsl:function name="v:resolve-link" as="map(*)">
    <xsl:param name="c" as="element()"/>
    <xsl:variable name="kind" select="if (v:has($c, 'tie')) then 'tie' else 'slur'"/>
    <xsl:variable name="n" select="v:nums(($c//path)[1]/@d)"/>
    <xsl:variable name="sx" select="$n[1]"/>
    <xsl:variable name="sy" select="$n[2]"/>
    <xsl:variable name="ex" select="if (count($n) ge 8) then $n[7] else $n[last() - 1]"/>
    <xsl:variable name="ey" select="if (count($n) ge 8) then $n[8] else $n[last()]"/>
    <xsl:variable name="sys" select="$c/ancestor::g[v:has(., 'system')][1]"/>
    <xsl:variable name="cands" select="$sys//g[v:has(., 'note')] ! map{'n': ., 'x': v:tx(v:head-use(.)), 'y': v:ty(v:head-use(.))}"/>
    <xsl:choose>
      <xsl:when test="$kind = 'tie'">
        <xsl:variable name="s" select="sort($cands[?x le $sx + 5][abs(?y - $sy) le 250], (),
                                            function($a) { (-$a?x, abs($a?y - $sy)) })[1]"/>
        <xsl:variable name="e" select="sort($cands[?x ge $ex - 40][abs(?y - $ey) le 250][empty($s) or ?x gt $s?x], (),
                                            function($a) { ($a?x, abs($a?y - $ey)) })[1]"/>
        <xsl:sequence select="map{'kind': 'tie', 'start': $s ! generate-id(?n), 'stop': $e ! generate-id(?n)}"/>
      </xsl:when>
      <xsl:otherwise>
        <xsl:variable name="s" select="sort($cands[abs(?x + 110 - $sx) le 500], (),
                                            function($a) { abs($a?x + 110 - $sx) + 0.3 * abs($a?y - $sy) })[1]"/>
        <xsl:variable name="e" select="sort($cands[abs(?x + 110 - $ex) le 500][empty($s) or ?x gt $s?x], (),
                                            function($a) { abs($a?x + 110 - $ex) + 0.3 * abs($a?y - $ey) })[1]"/>
        <xsl:sequence select="map{'kind': 'slur', 'start': $s ! generate-id(?n), 'stop': $e ! generate-id(?n)}"/>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>

  <xsl:function name="v:fermata" as="element()">
    <xsl:param name="f" as="element()"/>
    <fermata type="{if (v:glyph(($f//use)[1]) = ('E4C1','E4C5','E4C9')) then 'inverted' else 'upright'}"/>
  </xsl:function>

  <!-- ================================================================ -->
  <!-- Barlines                                                         -->
  <!-- ================================================================ -->

  <xsl:function name="v:barlines" as="element()*">
    <xsl:param name="m" as="element()"/>
    <xsl:variable name="x1" select="v:geom(($m/g[v:has(., 'staff')])[1])?x1"/>
    <xsl:for-each select="$m/g[v:has(., 'barLine')]">
      <xsl:variable name="w" select="path ! number((@stroke-width, 1)[1])"/>
      <xsl:variable name="x" select="v:nums(path[1]/@d)[1]"/>
      <xsl:variable name="loc" select="if ($x lt $x1 + 150 and count($m/g[v:has(., 'barLine')]) gt 1 and position() = 1) then 'left' else 'right'"/>
      <xsl:variable name="style" select="
        if (count($w) = 1) then (if ($w[1] ge 50) then 'heavy' else 'regular')
        else if ($w[1] eq $w[2]) then 'light-light'
        else if ($w[2] gt $w[1]) then 'light-heavy'
        else 'heavy-light'"/>
      <xsl:variable name="repeat" select="exists(.//(ellipse|circle))"/>
      <xsl:if test="$style ne 'regular' or $repeat">
        <barline location="{$loc}">
          <bar-style><xsl:value-of select="$style"/></bar-style>
          <xsl:if test="$repeat">
            <repeat direction="{if ($loc = 'left') then 'forward' else 'backward'}"/>
          </xsl:if>
        </barline>
      </xsl:if>
    </xsl:for-each>
  </xsl:function>

  <!-- ================================================================ -->
  <!-- Chord symbols                                                    -->
  <!-- ================================================================ -->

  <!-- SMuFL figured-bass / chord-symbol glyphs → ASCII -->
  <xsl:function name="v:harm-glyphs" as="xs:string">
    <xsl:param name="s" as="xs:string"/>
    <xsl:sequence select="
      replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace(replace($s,
        '[&#xEA63;&#x1D12B;]', 'bb'), '[&#xEA67;&#x1D12A;]', '##'),
        '[&#xEA64;&#xED60;&#x266D;]', 'b'), '[&#xEA66;&#xED62;&#x266F;]', '#'),
        '[&#xEA65;&#xED61;&#x266E;]', ''),
        '&#xE870;', 'o'), '&#xE871;', 'ø'), '&#xE872;', '+'), '&#xE873;', 'Δ'), '&#xE874;', '-'),
        '°', 'o'), '&#160;', ' '), '[&#xE000;-&#xF8FF;]', ''), '\s+', ' ')"/>
  </xsl:function>

  <xsl:function name="v:alter-of" as="xs:integer">
    <xsl:param name="a" as="xs:string"/>
    <xsl:sequence select="map{'b':-1, 'bb':-2, '#':1, '##':2}($a)"/>
  </xsl:function>

  <xsl:function name="v:kind" as="xs:string">
    <xsl:param name="s" as="xs:string"/>
    <xsl:variable name="tab" select="map{
      '':'major', 'M':'major', 'maj':'major', 'Δ':'major',
      'm':'minor', '-':'minor', 'mi':'minor', 'min':'minor',
      '7':'dominant',
      'maj7':'major-seventh', 'M7':'major-seventh', 'Δ7':'major-seventh', 'ma7':'major-seventh', 'j7':'major-seventh',
      'm7':'minor-seventh', '-7':'minor-seventh', 'mi7':'minor-seventh', 'min7':'minor-seventh',
      'm7b5':'half-diminished', '-7b5':'half-diminished', 'mi7b5':'half-diminished', 'ø':'half-diminished', 'ø7':'half-diminished',
      'o':'diminished', 'dim':'diminished', 'o7':'diminished-seventh', 'dim7':'diminished-seventh',
      '+':'augmented', 'aug':'augmented', '+7':'augmented-seventh', '7#5':'augmented-seventh', 'aug7':'augmented-seventh',
      '6':'major-sixth', 'm6':'minor-sixth', '-6':'minor-sixth', 'mi6':'minor-sixth',
      '9':'dominant-ninth', 'maj9':'major-ninth', 'M9':'major-ninth', 'Δ9':'major-ninth',
      'm9':'minor-ninth', '-9':'minor-ninth', 'mi9':'minor-ninth',
      '11':'dominant-11th', 'm11':'minor-11th', '-11':'minor-11th',
      '13':'dominant-13th', 'maj13':'major-13th', 'm13':'minor-13th',
      'sus':'suspended-fourth', 'sus4':'suspended-fourth', '7sus':'suspended-fourth', '7sus4':'suspended-fourth',
      'sus2':'suspended-second',
      'm(maj7)':'major-minor', 'mMaj7':'major-minor', 'mM7':'major-minor', '-Δ7':'major-minor',
      '5':'power' }"/>
    <xsl:sequence select="
      if (map:contains($tab, $s)) then $tab($s)
      else if (matches($s, '^(m|-)') and not(starts-with($s, 'maj')) and contains($s, '7')) then 'minor-seventh'
      else if (matches($s, '^(m|-)') and not(starts-with($s, 'maj'))) then 'minor'
      else if (matches($s, '^(maj|M|Δ)')) then 'major-seventh'
      else if (matches($s, '^(o|dim)')) then 'diminished'
      else if (matches($s, '^(\+|aug)')) then 'augmented'
      else if (matches($s, '^(7|9|11|13)')) then 'dominant'
      else 'major'"/>
  </xsl:function>

  <xsl:function name="v:dynam-glyphs" as="xs:string">
    <xsl:param name="s" as="xs:string"/>
    <xsl:sequence select="translate(replace($s, '&#160;', ' '),
      '&#xE520;&#xE521;&#xE522;&#xE523;&#xE524;&#xE525;&#xE526;', 'pmfrszn')"/>
  </xsl:function>

</xsl:stylesheet>
