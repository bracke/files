with Ada.Containers;
with Ada.IO_Exceptions;
with Ada.Strings.Unbounded;

package body Files.IO.Record_Fields is
   procedure Output_String
     (Stream     : not null access Ada.Streams.Root_Stream_Type'Class;
      Value      : String;
      Max_Length : Natural) is
   begin
      if Value'Length > Max_Length then
         raise Ada.IO_Exceptions.Use_Error;
      end if;
      String'Output (Stream, Value);
   end Output_String;

   function Input_String
     (Stream     : not null access Ada.Streams.Root_Stream_Type'Class;
      Max_Length : Natural) return String
   is
      First : constant Integer := Integer'Input (Stream);
      Last  : constant Integer := Integer'Input (Stream);
   begin
      if First < Positive'First
        or else Last < First - 1
        or else
          (Last >= First
           and then Long_Long_Integer (Last) - Long_Long_Integer (First) + 1 >
             Long_Long_Integer (Max_Length))
      then
         raise Ada.IO_Exceptions.Data_Error;
      end if;

      declare
         Result : String (First .. Last);
      begin
         String'Read (Stream, Result);
         return Result;
      end;
   end Input_String;

   procedure Output_Strings
     (Stream     : not null access Ada.Streams.Root_Stream_Type'Class;
      Value      : Files.Types.String_Vectors.Vector;
      Max_Count  : Natural;
      Max_Length : Natural)
   is
      use type Ada.Containers.Count_Type;
   begin
      if Value.Length > Ada.Containers.Count_Type (Max_Count)
        or else (for some Item of Value => Ada.Strings.Unbounded.Length (Item) > Max_Length)
      then
         raise Ada.IO_Exceptions.Use_Error;
      end if;
      Natural'Output (Stream, Natural (Value.Length));
      for Item of Value loop
         String'Output (Stream, Ada.Strings.Unbounded.To_String (Item));
      end loop;
   end Output_Strings;

   function Input_Strings
     (Stream     : not null access Ada.Streams.Root_Stream_Type'Class;
      Max_Count  : Natural;
      Max_Length : Natural;
      Min_Count  : Natural := 0) return Files.Types.String_Vectors.Vector
   is
      Count  : constant Natural := Natural'Input (Stream);
      Result : Files.Types.String_Vectors.Vector;
   begin
      if Count not in Min_Count .. Max_Count then
         raise Ada.IO_Exceptions.Data_Error;
      end if;
      Result.Reserve_Capacity (Ada.Containers.Count_Type (Count));
      for Index in 1 .. Count loop
         Result.Append (Ada.Strings.Unbounded.To_Unbounded_String (Input_String (Stream, Max_Length)));
      end loop;
      return Result;
   end Input_Strings;

   function To_Bytes (Text : String) return Ada.Streams.Stream_Element_Array is
      Data : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Text'Length));
   begin
      for Index in Text'Range loop
         Data (Ada.Streams.Stream_Element_Offset (Index - Text'First + 1)) := Character'Pos (Text (Index));
      end loop;
      return Data;
   end To_Bytes;

end Files.IO.Record_Fields;
