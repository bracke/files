with Ada.Strings.Unbounded;

package body Files.Drop_Events is
   use Ada.Strings.Unbounded;

   procedure Queue
     (Source : in out Drop_Event_Source;
      Paths  : Files.Types.String_Vectors.Vector;
      Mode   : Files.File_System_Types.Drop_Import_Mode := Files.File_System_Types.Drop_Copy)
   is
      Dropped : Waiting_Drop := (Paths => <>, Mode => Mode);
      Held    : Natural := 0;
   begin
      for Drop of Source.Waiting loop
         Held := Held + Natural (Drop.Paths.Length);
      end loop;
      if Natural (Paths.Length) > Max_Paths - Held then
         --  Importing only the first part would report success for a drop
         --  that silently left files behind.
         Source.Overflowed := True;
         return;
      end if;

      for Path of Paths loop

         if Length (Path) > 0 then
            --  GLFW supplies native path bytes, not user-entered text. Leading
            --  and trailing spaces are valid filename bytes and must survive
            --  the event queue unchanged.
            Dropped.Paths.Append (Path);
         end if;
      end loop;
      if not Dropped.Paths.Is_Empty then
         Source.Waiting.Append (Dropped);
      end if;
   end Queue;

   function Has_Pending
     (Source : Drop_Event_Source)
      return Boolean is
   begin
      return not Source.Waiting.Is_Empty;
   end Has_Pending;

   function Take_Overflow
     (Source : in out Drop_Event_Source)
      return Boolean
   is
      Overflowed : constant Boolean := Source.Overflowed;
   begin
      Source.Overflowed := False;
      return Overflowed;
   end Take_Overflow;

   procedure Take
     (Source : in out Drop_Event_Source;
      Paths  : out Files.Types.String_Vectors.Vector;
      Mode   : out Files.File_System_Types.Drop_Import_Mode) is
   begin
      if Source.Waiting.Is_Empty then
         Paths := Files.Types.String_Vectors.Empty_Vector;
         Mode := Files.File_System_Types.Drop_Copy;
         return;
      end if;
      Paths := Source.Waiting.First_Element.Paths;
      Mode := Source.Waiting.First_Element.Mode;
      Source.Waiting.Delete_First;
   end Take;

end Files.Drop_Events;
