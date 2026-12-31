with Ada.Streams;
with Ada.Strings.Unbounded;
with Files.Diagnostics;
with Files.IO.Fs_Primitives;

package body Files.Documents.Held_Files is
   use type Ada.Streams.Stream_Element_Offset;
   use type Hostkit.File_Identities.Entry_Identity;
   use type Pdflib.Byte_Count;

   protected body Turn is
      entry Seize when not Taken is
      begin
         Taken := True;
      end Seize;

      procedure Release is
      begin
         Taken := False;
      end Release;
   end Turn;

   overriding procedure Finalize (Item : in out File_Handle) is
   begin
      Hostkit.Descriptors.Close (Item.Descriptor);
   end Finalize;

   --  Open the file at Path, and say which it is and how large.
   procedure Look
     (Item     : in out File_Handle;
      Path     : String;
      Identity : out Hostkit.File_Identities.Entry_Identity;
      Size     : out Pdflib.Byte_Count;
      Opened   : out Boolean)
   is
   begin
      Hostkit.Descriptors.Close (Item.Descriptor);
      Identity := (others => <>);
      Size := 0;
      --  In the mode that never waits for a pipe's other end.
      Opened := Hostkit.Descriptors.Open_File (Path, Hostkit.Descriptors.Open_Read_For_Following, Item.Descriptor);
      if Opened then
         Identity := Hostkit.Descriptors.Identity_Of (Item.Descriptor);
         Size := Pdflib.Byte_Count (Files.IO.Fs_Primitives.Size (Path));
      end if;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Documents.Held_Files");
         Hostkit.Descriptors.Close (Item.Descriptor);
         Opened := False;
   end Look;

   procedure Open (Item : in out Held_File; Path : String; Opened : out Boolean) is
   begin
      Item.Path := Ada.Strings.Unbounded.To_Unbounded_String (Path);
      Look (Item.Handle, Path, Item.Identity, Item.Size, Opened);
   end Open;

   procedure Let_Go (Item : in out Held_File) is
   begin
      Hostkit.Descriptors.Close (Item.Handle.Descriptor);
   end Let_Go;

   procedure Take_Up (Item : in out Held_File; Same : out Boolean) is
      Identity : Hostkit.File_Identities.Entry_Identity;
      Size     : Pdflib.Byte_Count;
   begin
      Look (Item.Handle, Ada.Strings.Unbounded.To_String (Item.Path), Identity, Size, Same);
      Same := Same and then Identity = Item.Identity and then Size = Item.Size;
   end Take_Up;

   overriding function Length (Item : Held_File) return Pdflib.Byte_Count is (Item.Size);

   overriding function Current (Item : Held_File) return Boolean is
     (Hostkit.Descriptors.Is_Valid (Item.Handle.Descriptor));

   overriding procedure Read_At
     (Item   : in out Held_File;
      Offset : Pdflib.Byte_Count;
      Buffer : out Pdflib.Byte_Array;
      OK     : out Boolean)
   is
      --  A byte and a stream element are laid out alike.
      Raw  : Ada.Streams.Stream_Element_Array (1 .. Buffer'Length) with Import, Address => Buffer'Address;
      Done : Ada.Streams.Stream_Element_Offset := 0;
      Last : Ada.Streams.Stream_Element_Offset;
   begin
      Buffer := [others => 0];
      Item.Reading.Seize;
      begin
         OK := Hostkit.Descriptors.Set_Position (Item.Handle.Descriptor, Long_Long_Integer (Offset));
         while OK and then Done < Raw'Last loop
            case Hostkit.Descriptors.Read (Item.Handle.Descriptor, Raw (Done + 1 .. Raw'Last), Last) is
               when Hostkit.Descriptors.Transfer_Ok => Done := Last;
               when Hostkit.Descriptors.Transfer_Interrupted => null;
               when others => OK := False;
            end case;
         end loop;
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.Documents.Held_Files");
            OK := False;
      end;
      Item.Reading.Release;
   end Read_At;

end Files.Documents.Held_Files;
