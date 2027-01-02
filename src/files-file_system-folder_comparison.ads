with Files.Folder_Differences;

--  Comparing what two folders hold, all the way down.
package Files.File_System.Folder_Comparison is

   --  Compare two folders. Files of one size and time are alike; of one size
   --  and another time they are read. Links are compared by what they name
   --  and never followed, hidden entries are compared as any other.
   --
   --  @param Left A folder.
   --  @param Right Another, neither of them inside the other.
   --  @param Limit The longest it may take; what was not reached by then is
   --    left out, or unclear.
   --  @return How they differ, ordered by path.
   function Compared
     (Left  : String;
      Right : String;
      Limit : Duration := 300.0) return Files.Folder_Differences.Comparison;

end Files.File_System.Folder_Comparison;
