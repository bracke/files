with Files.Folder_Differences;

--  How two folders differ, as a text shown in a window of its own.
package Files.Extracting.Folder_Report is

   --  Write the text.
   --
   --  @param Left The left folder compared.
   --  @param Right The right one.
   --  @param Found How they differ.
   --  @return The work's folder, as Files.Extracting.Start gives one; ""
   --    when it could not be made.
   function Start (Left, Right : String; Found : Files.Folder_Differences.Comparison) return String;

end Files.Extracting.Folder_Report;
