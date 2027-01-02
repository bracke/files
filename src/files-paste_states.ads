with Ada.Containers.Vectors;
with Ada.Real_Time;
with Files.Jobs.Copy_Context;
with Files.File_System_Types;
with Files.Paste;
with Files.Types;
with Files.Undo.History;

--  A window's paste in progress: the replace-or-skip prompt and the paste
--  being carried out. Held by the window model (Files.Model) and read and
--  set through Files.Model.Pasting; kept apart from Files.Model so the
--  model's spec need not name the copy batch and undo types they carry.
package Files.Paste_States is
   subtype UString is Files.Types.UString;

   --  The replace-or-skip prompt shown when a paste meets existing names.
   --  Every default is the closed state, as for Execution_State.
   type Conflict_State is record
      Active           : Boolean := False;
      Items            : Files.Paste.Work_Item_Vectors.Vector;
      Existing         : Files.Types.String_Vectors.Vector;
      Overrides        : Files.Paste.Item_Decision_Vectors.Vector;
      Policy           : Files.Paste.Conflict_Policy := Files.Paste.Policy_Ask;
      Mode             : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy;
      Index            : Natural := 0;
      Apply_All        : Boolean := False;
      Clears_Clipboard : Boolean := True;
   end record;

   --  One paste (or drop) being carried out, action by action. Every field's
   --  default is the idle state, so a paste starts and ends by assigning a
   --  fresh aggregate rather than clearing each field by hand.
   type Execution_State is record
      Active                  : Boolean := False;
      Copy_Context            : Files.Jobs.Copy_Context.Session;
      Actions                 : Files.Paste.Resolved_Action_Vectors.Vector;
      Cursor                  : Natural := 0;
      Done                    : Natural := 0;
      Total                   : Natural := 0;
      Mode                    : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy;
      Cancelled               : Boolean := False;
      Clears_Clipboard        : Boolean := True;
      Current                 : UString;
      First_Dest              : UString;
      --  Each write: the destination (From), its source (To), and the
      --  identity and tree revision it was published with, Verified when
      --  the published entry was checked.
      Written                 : Files.Undo.History.Recorded_Item_Vectors.Vector;
      --  Destinations a Replace overwrote during this paste, preserved so the
      --  undo entry can restore each to its own recorded original path.
      Replaced                : Files.Undo.History.Recorded_Original_Vectors.Vector;
      --  Bytes copied: by the actions done and by the one running, of how
      --  many in all (0 while unknown), and how fast, measured from
      --  Rate_Bytes at Rate_Since. Read_At: when they were last read.
      Copied_Before           : Long_Long_Integer := 0;
      Copied_Now              : Long_Long_Integer := 0;
      Bytes_Total             : Long_Long_Integer := 0;
      Bytes_Measured          : Boolean := False;
      Bytes_A_Second          : Long_Long_Integer := 0;
      Rate_Bytes              : Long_Long_Integer := 0;
      Rate_Since              : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
      Read_At                 : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   end record;

   --  A paste asked for while another job ran: what Operations.Paste.Begin_Paste_To
   --  is to be given once that has ended.
   type Waiting_Paste is record
      Sources        : Files.Types.String_Vectors.Vector;
      Destination    : UString;
      Mode           : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy;
      From_Clipboard : Boolean := True;
   end record;

   package Waiting_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Waiting_Paste);

end Files.Paste_States;
