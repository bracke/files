--  How far a helper's copy has got, for the window to show: the helper counts
--  the bytes it copied in a file of its job's private directory, which the
--  window reads. It is words for the progress panel alone, so nothing is made
--  durable for it and no failure of it is said.
package Files.Jobs.Progress is

   --  Count bytes copied; written at most every fifth of a second. Nothing
   --  outside a helper.
   --
   --  @param Bytes How many more.
   procedure Note_Copied (Bytes : Natural);

   --  Write the count as it is, at the end of the helper's work.
   procedure Settle;

   --  @param Path The count's file in a job's directory
   --    (Files.Protocol_Names.Copied_File).
   --  @return What its helper counted so far; 0 when it has written nothing.
   function Copied (Path : String) return Long_Long_Integer;

end Files.Jobs.Progress;
