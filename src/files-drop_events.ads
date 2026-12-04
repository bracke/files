with Ada.Containers.Vectors;
with Files.File_System_Types;
with Files.Types;

--  Drop event-source backend shared by native callbacks and automation tests.
package Files.Drop_Events is

   --  The most paths one drop may carry. A larger drop is refused whole
   --  (Take_Overflow) rather than imported in part.
   Max_Paths : constant Positive := 65_536;

   type Drop_Event_Source is private;

   --  Queue a drop event, filtering empty path entries, after any drop still
   --  waiting (one dropped while an overlay owns the input, or a paste runs):
   --  each is taken in turn, with its own import mode. A drop that would
   --  make the paths waiting more than the backend limit is refused whole
   --  (see Take_Overflow) rather than silently imported in part; the drops
   --  already waiting stay.
   --
   --  @param Source Drop event source to update.
   --  @param Paths Source paths reported by the native event source.
   --  @param Mode Import mode to apply when the event is drained.
   procedure Queue
     (Source : in out Drop_Event_Source;
      Paths  : Files.Types.String_Vectors.Vector;
      Mode   : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy);

   --  Return whether Source has a queued drop event.
   --
   --  @param Source Drop event source to inspect.
   --  @return True when at least one drop is queued.
   function Has_Pending
     (Source : Drop_Event_Source)
      return Boolean;

   --  Report, once, that a drop was refused for exceeding the path limit.
   --
   --  @param Source Drop event source to drain.
   --  @return True when a drop was refused since the last call.
   function Take_Overflow
     (Source : in out Drop_Event_Source)
      return Boolean;

   --  Take the oldest drop waiting.
   --
   --  @param Source Drop event source to drain.
   --  @param Paths Its source paths; empty when none waits.
   --  @param Mode Its import mode.
   procedure Take
     (Source : in out Drop_Event_Source;
      Paths  : out Files.Types.String_Vectors.Vector;
      Mode   : out Files.File_System_Types.Drop_Import_Mode);

private
   --  One drop: its paths and how they are imported.
   type Waiting_Drop is record
      Paths : Files.Types.String_Vectors.Vector;
      Mode  : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy;
   end record;

   package Drop_Vectors is new Ada.Containers.Vectors (Positive, Waiting_Drop);

   type Drop_Event_Source is record
      Waiting    : Drop_Vectors.Vector;
      Overflowed : Boolean := False;
   end record;

end Files.Drop_Events;
