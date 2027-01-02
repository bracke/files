with Files.Application.Window_Polls;
with Files.Controller.Testing;
with Files.File_System.Checksums;
with Files.Model.Command_Palette;
with Files.Model.Info_Pane;
with Files.Overlays.Command_Palette;
with Files.Prompts;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
with Guikit.Input;
separate (Files_Suite.Info)
   --  Any kind of checksum is read out of what a page or a tool gives, the
   --  file's own of that kind computed, and the info pane says whether they
   --  match. The same prompts read dates and sizes.
   procedure Test_Verify_A_Checksum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Model.Checksum_State;
      use type Files.Prompts.Picture_Size;
      package Info_Pane renames Files.Model.Info_Pane;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Model    : Files.Model.Window_Model;
      Text     : constant String := Join (Root, "abc.txt");
      --  "abc", as RFC 1321 and FIPS 180-2 give it.
      MD5      : constant String := "900150983cd24fb0d6963f7d28e17f72";
      SHA_1    : constant String := "a9993e364706816aba3e25717850c26c9cd0d89d";
      SHA_384  : constant String :=
        "cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed"
        & "8086072ba1e7cc2358baeca134c825a7";
      SHA_512  : constant String :=
        "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a"
        & "2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f";

      procedure Check (Expected : String) is
      begin
         Files_Suite.Support.Assert_Equal
           (Ada.Strings.Unbounded.To_String (Files.File_System.Checksums.Checksum_Of (Text, Expected'Length).Hex),
            Expected, Files.Prompts.Checksum_Name (Expected));
      end Check;

      --  Compare the file with Typed, and answer what the pane has then.
      function Found_By (Typed : String) return String is
         State : Files.Model.Checksum_State := Files.Model.Checksum_Wanted;
         Hex   : Ada.Strings.Unbounded.Unbounded_String;
      begin
         Files_Suite.Support.Models.Run_Command (Files.Commands.Verify_Checksum_Command, Model);
         Files.Model.Command_Palette.Set_Query (Model, Typed);
         Files.Overlays.Command_Palette.Ensure_Listed (Model);
         declare
            Unused : constant Files.Controller.Controller_Result :=
              Files.Controller.Testing.Handle_Key (Model, Settings, Guikit.Input.Key_Return);
         begin
            null;
         end;
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Files.Application.Window_Polls.Poll_Selected_Item_Extra (Model, Files.Application.Window_Key (403));
            Info_Pane.Checksum_For (Model, Files.Model.Selection.Selected_Item (Model), State, Hex);
            exit when State /= Files.Model.Checksum_Wanted;
         end loop;
         Assert (State = Files.Model.Checksum_Ready, "it is read");
         return Ada.Strings.Unbounded.To_String (Hex);
      end Found_By;

      procedure Check_Time (Typed, Expected : String) is
         Value : Ada.Calendar.Time;
      begin
         Files_Suite.Support.Assert_Equal
           ((if Files.Prompts.Typed_Time (Typed, Value) then Files.Prompts.Time_Text (Value) else ""),
            Expected, "the time " & Typed);
      end Check_Time;
   begin
      Reset_Root;
      Write_Binary_File (Text, "abc");
      Check (MD5);
      Check (SHA_1);
      Check (SHA_384);
      Check (SHA_512);
      Files_Suite.Support.Assert_Equal
        (Files.Prompts.Checksum_Digits ("MD5 (abc.txt) = 900150983CD24FB0D6963F7D28E17F72"), MD5, "after its kind");
      Files_Suite.Support.Assert_Equal (Files.Prompts.Checksum_Digits (SHA_1 & " *abc.txt"), SHA_1, "before its file");
      Files_Suite.Support.Assert_Equal (Files.Prompts.Checksum_Digits ("sha1:" & SHA_1), SHA_1, "behind a colon");
      Files_Suite.Support.Assert_Equal (Files.Prompts.Checksum_Digits (MD5 & "0"), "", "a digit too many is none");

      Files_Suite.Support.Models.Open_Folder (Model, Root, Settings);
      Select_Name (Model, "abc.txt");
      Files_Suite.Support.Assert_Equal (Found_By (MD5 & "  abc.txt"), MD5, "the kind given is read");
      Files_Suite.Support.Assert_Equal (Info_Pane.Checksum_Expected (Model), MD5, "and the one given kept beside it");
      Files_Suite.Support.Assert_Equal
        (Found_By ([1 .. 40 => 'a']), SHA_1, "the file's own, when another was given");

      Check_Time ("2026-12-31", "2026-12-31 00:00:00");
      Check_Time (" 2026-02-28T23:59 ", "2026-02-28 23:59:00");
      Check_Time ("31.12.2026 18:30:05", "2026-12-31 18:30:05");
      Check_Time ("2026-02-30", "");
      Check_Time ("2026-12-31 18", "");
      Check_Time ("2026-12-31 24:00", "");
      Check_Time ("31-12-2026", "");
      Check_Time ("", "");
      Assert (Files.Prompts.Typed_Picture_Size ("1920 x 1080") = (Files.Prompts.Fit_Within, 1920, 1080), "a box");
      Assert (Files.Prompts.Typed_Picture_Size ("50%") = (Files.Prompts.Percent, 50, 0), "a percentage");
      Assert (Files.Prompts.Typed_Picture_Size ("800") = (Files.Prompts.Longest_Side, 800, 0), "a side");
      Assert (Files.Prompts.Typed_Picture_Size ("0x5") = (others => <>), "nothing is no size");
   end Test_Verify_A_Checksum;
