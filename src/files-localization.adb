with Files.Diagnostics;
with Files.Resources;

package body Files.Localization is

   --  A catalog shard or humanize's phrases that did not load, in files'
   --  diagnostics.
   procedure Trace (Message : String) is
   begin
      Files.Diagnostics.Trace ("Files.Localization", Message);
   end Trace;

   procedure Locate_Locale_Data is
   begin
      Guikit.Locales.Locate_Locale_Data (Files.Resources.Share_Path ("i18n"));
   end Locate_Locale_Data;

begin
   --  files' catalogs, found from the executable (Files.Resources): ""
   --  when it cannot tell where it is, and every text is then its key.
   Guikit.Localization.Configure
     (Catalogue        => Files.Resources.Share_Path ("files.catalog"),
      Locale_Directory => Files.Resources.Share_Path ("locales"),
      Prefix           => "files",
      Trace            => Trace'Access);
end Files.Localization;
