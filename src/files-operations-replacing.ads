with Files.File_System;
with Files.Model;
with Files.Operations.Undo_Recording;

--  Putting a new version of a file in its place: the old one is kept aside
--  for Undo to bring back, the new one has its access rights, owner and
--  attributes.
private package Files.Operations.Replacing is

   --  Put Staged in Target's place and record the Undo that reverses it.
   --  Labels and favorites stay with Target, as it is the same file to the
   --  user.
   --
   --  @param Model Model whose history records it.
   --  @param Staged The new version, in a stage on Target's volume.
   --  @param Target The file to replace.
   --  @param Undo Whether the Undo was recorded.
   --  @return Success when Target is the new version; else Target is as it was,
   --    or, when that could not be put back, held for recovery and recorded.
   function Put_In_Place
     (Model  : in out Files.Model.Window_Model;
      Staged : String;
      Target : String;
      Undo   : out Files.Operations.Undo_Recording.Undo_Outcome)
      return Files.File_System.Mutation_Result;

end Files.Operations.Replacing;
