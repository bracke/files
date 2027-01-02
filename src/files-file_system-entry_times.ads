with Ada.Calendar;
with Hostkit.Metadata_Copy;

--  Changing when a file or folder was last changed, as its Undo puts it back.
package Files.File_System.Entry_Times is

   --  Give the entry at Path another time of change. When it was last read
   --  stays as it was.
   --
   --  @param Path A file or folder, no link.
   --  @param Modified When it was last changed from now on.
   --  @param Before Its times until now, when it succeeded.
   --  @param After Its times now, when it succeeded.
   --  @param Identity The entry's identity from now on (Files.File_Identities.Token).
   --  @return Success, or the error key saying why not.
   function Set_Modified
     (Path     : String;
      Modified : Ada.Calendar.Time;
      Before   : out Hostkit.Metadata_Copy.Entry_Times;
      After    : out Hostkit.Metadata_Copy.Entry_Times;
      Identity : out UString)
      return Mutation_Result;

   --  Give the entry at Path times it had, when it is still the same one.
   --
   --  @param Path A file or folder.
   --  @param Expected Its identity as recorded.
   --  @param Times The times.
   --  @return Whether it has them now.
   function Put_Back
     (Path     : String;
      Expected : String;
      Times    : Hostkit.Metadata_Copy.Entry_Times)
      return Boolean;

end Files.File_System.Entry_Times;
