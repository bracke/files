with Hostkit.Descriptors;
with Hostkit.File_Identities;
with Pdflib.Inputs;
private with Ada.Finalization;

--  The file pdflib reads a document from. It is open only while it is read
--  (Let_Go), and others may rename, replace or delete it meanwhile, on
--  Windows too: a document kept for its preview holds up neither an operation
--  on the file nor taking out the volume it lies on.
private package Files.Documents.Held_Files is

   type Held_File is limited new Pdflib.Inputs.Reader with private;

   --  Open the file at Path, in place of the one held.
   --
   --  @param Item The reader.
   --  @param Path The file.
   --  @param Opened Whether it can be read.
   procedure Open (Item : in out Held_File; Path : String; Opened : out Boolean);

   --  Close the file until Take_Up.
   --
   --  @param Item The reader.
   procedure Let_Go (Item : in out Held_File);

   --  Open the file again after Let_Go.
   --
   --  @param Item The reader.
   --  @param Same Whether it is the one there was, as large as it was.
   procedure Take_Up (Item : in out Held_File; Same : out Boolean);

   overriding function Length (Item : Held_File) return Pdflib.Byte_Count;

   overriding function Current (Item : Held_File) return Boolean;

   overriding procedure Read_At
     (Item   : in out Held_File;
      Offset : Pdflib.Byte_Count;
      Buffer : out Pdflib.Byte_Array;
      OK     : out Boolean);

private

   --  One reader at a time: a read is a position and then the bytes there.
   protected type Turn is
      entry Seize;
      procedure Release;
   private
      Taken : Boolean := False;
   end Turn;

   type File_Handle is new Ada.Finalization.Limited_Controlled with record
      Descriptor : Hostkit.Descriptors.Descriptor := Hostkit.Descriptors.Invalid;
   end record;

   overriding procedure Finalize (Item : in out File_Handle);

   type Held_File is limited new Pdflib.Inputs.Reader with record
      Handle   : File_Handle;
      Reading  : Turn;
      Path     : Files.Types.UString;
      Identity : Hostkit.File_Identities.Entry_Identity;
      Size     : Pdflib.Byte_Count := 0;
   end record;

end Files.Documents.Held_Files;
