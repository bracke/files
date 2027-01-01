with Ada.Exceptions;
with Ada.Streams;
with Files.IO.Durable_Writes;
with Files.IO.Errors;
separate (Files_Suite.Operations)
   --  A name found taken may be free again before anyone looks: that is no
   --  failure, and the next name is tried. It once lost a book its cover.
   procedure Test_Temporaries_Made_At_Once (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      protected Failures is
         procedure Note (Said : String);
         function Count return Natural;
         function First return String;
      private
         Noted : Natural := 0;
         Text  : Unbounded_String;
      end Failures;

      protected body Failures is
         procedure Note (Said : String) is
         begin
            if Noted = 0 then
               Text := To_Unbounded_String (Said);
            end if;
            Noted := Noted + 1;
         end Note;

         function Count return Natural is (Noted);
         function First return String is (To_String (Text));
      end Failures;

      procedure Write_Nothing (Stream : not null access Ada.Streams.Root_Stream_Type'Class) is null;
   begin
      Reset_Root;
      declare
         task type Maker;

         task body Maker is
            Temporary, Identity : Unbounded_String;
         begin
            for Pass in 1 .. 500 loop
               begin
                  Files.IO.Durable_Writes.Write_Private_Temporary
                    (Join (Root, "shared"), Write_Nothing'Access, Temporary, Identity);
                  Files.IO.Durable_Writes.Remove_Owned (To_String (Temporary), To_String (Identity));
               exception
                  when Error : others =>
                     Failures.Note
                       ("error" & Files.IO.Errors.Last_Code'Image & ": "
                        & Ada.Exceptions.Exception_Information (Error));
               end;
            end loop;
         end Maker;

         Makers : array (1 .. 4) of Maker;
         pragma Unreferenced (Makers);
      begin
         null;
      end;
      Assert (Failures.Count = 0, "no temporary is refused:" & Failures.Count'Image & " were; " & Failures.First);
   end Test_Temporaries_Made_At_Once;
