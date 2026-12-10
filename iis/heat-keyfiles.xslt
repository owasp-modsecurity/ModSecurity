<?xml version="1.0" encoding="utf-8"?>
<!--
    heat transform (heat dir ... -t iis\heat-keyfiles.xslt): leaves out
    libapr-1.dll, which installer.wxs installs as the key file of the ModSec64
    and ModSec32 components, as 2.9.7 did. During a major upgrade these
    components are only shared with the installed 2.9.7 if their key path is
    the same file; otherwise the uninstall of 2.9.7 deletes the module files.
-->
<xsl:stylesheet version="1.0"
    xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:wix="http://schemas.microsoft.com/wix/2006/wi">
    <xsl:output method="xml" indent="yes" />
    <xsl:key name="keyfile"
        match="wix:Component[wix:File[translate(substring(@Source, string-length(@Source) - 12), 'LIBAPR', 'libapr') = '\libapr-1.dll']]"
        use="@Id" />
    <xsl:template match="@*|node()">
        <xsl:copy>
            <xsl:apply-templates select="@*|node()" />
        </xsl:copy>
    </xsl:template>
    <xsl:template match="wix:Component[key('keyfile', @Id)]" />
    <xsl:template match="wix:ComponentRef[key('keyfile', @Id)]" />
</xsl:stylesheet>
