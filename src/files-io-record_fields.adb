with Ada.IO_Exceptions;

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
   function To_Bytes (Text : String) return Ada.Streams.Stream_Element_Array is
      Data : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Text'Length));
   begin
      for Index in Text'Range loop
         Data (Ada.Streams.Stream_Element_Offset (Index - Text'First + 1)) := Character'Pos (Text (Index));
      end loop;
      return Data;
   end To_Bytes;

end Files.IO.Record_Fields;
