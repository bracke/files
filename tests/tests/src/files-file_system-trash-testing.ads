with Ada.Calendar;

--  Test-only access to Files.File_System.Trash's private part: the native
--  backends' adapters, the info file's date, and the hooks that make a
--  native trash refuse, keep where it put an item to itself, or find
--  another item in a restored one's place.
package Files.File_System.Trash.Testing is

   --  What the private native trash request for an entry says, and what
   --  evaluating it (Evaluate_Native_Trash, which moves nothing) found: the
   --  private request's and result's fields side by side.
   type Native_Evaluation is record
      Requires_Native_Api     : Boolean := False;
      Can_Use_Current_Process : Boolean := False;
      Supported               : Boolean := False;
      Attempted               : Boolean := False;
      Completed               : Boolean := False;
      Error_Key               : UString;
   end record;

   --  Build the native trash request the current environment needs for
   --  Path and evaluate it, moving nothing.
   --
   --  @param Path Filesystem path requested for native trash handling.
   --  @return The request's and the evaluation's fields.
   function Evaluate_Native_Trash_For (Path : String) return Native_Evaluation;

   --  The DeletionDate text a trash info file records for Value.
   --
   --  @param Value The deletion time.
   --  @return Local time, whole seconds.
   function Trash_Deletion_Date
     (Value : Ada.Calendar.Time)
      return String;

   --  From now on, once a restore from a trash on another device has copied
   --  the item back, put another file (of "another item") in its place under
   --  the same name before the trash copy is removed, as emptying the trash
   --  and trashing something else would. It fires once; arming it again
   --  rearms it.
   procedure Change_Trashed_After_Copy;

   --  Put nothing in a restored item's place any more.
   procedure Stop_Changing_Trashed;

   --  Make the native trash refuse every item (True) or behave again.
   --
   --  @param Refuse Whether to refuse.
   procedure Refuse_Native_Trash (Refuse : Boolean);

   --  Make the trash report success without saying where the item went
   --  (True), as some hosts do, or report it again.
   --
   --  @param Withhold Whether to withhold the location.
   procedure Withhold_Trash_Location (Withhold : Boolean);

   --  The private Info_Codec's Encode: a trash info file's Path= value.
   --
   --  @param Path An original path, as bytes.
   --  @return Its percent-encoded form.
   function Encode_Info_Path (Path : String) return String;

   --  The private Info_Codec's Decode.
   --
   --  @param Value A Path= value.
   --  @return The original path it encodes.
   function Decode_Info_Path (Value : String) return String;

   --  Move an entry to trash when a supported trash backend is available
   --  (Files.File_System.Trash.Move_To_Trash, where the trash puts it not
   --  asked).
   --
   --  @param Path Entry to move to trash.
   --  @return Mutation result with a localized error key on failure.
   function Move_To_Trash (Path : String) return Mutation_Result;
end Files.File_System.Trash.Testing;
