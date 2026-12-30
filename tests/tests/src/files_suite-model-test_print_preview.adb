with Files.Events;
with Files.Input_Actions;
with Files.Interaction;
with Files.Model.Printing;
with Files.Model.Quick_Look;
with Files.Print_Types;
with Files.Printing;
with Files.Printing.Testing;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Testing;
with Files.UI_Types;

separate (Files_Suite.Model)
   --  A preview is printed from its toolbar or by Ctrl+P: the dialog waits
   --  for the printers and the page count, takes keys and clicks, and asks
   --  for the job; the pages are the whole file's, and lp gets them as asked.
   procedure Test_Print_Preview (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use Files.Print_Types;
      use type Files.Types.String_Vectors.Vector;
      package PR renames Files.Model.Printing;
      package QL renames Files.Model.Quick_Look;

      LH       : constant Positive := 20;
      Width    : constant Natural := 900;
      Height   : constant Natural := 500;
      Control  : constant Guikit.Input.Modifier_Set := [Guikit.Input.Control_Key => True, others => False];
      Path     : constant String := Ada.Directories.Compose (Files_Suite.Support.Disk.Root, "print-me.txt");
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Own      : Files.Model.Window_Model;
      Printers : Printer_List;

      procedure Press (Key : Guikit.Input.Key_Code; Held : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) is
         Result : Files.Interaction.Interaction_Result;
      begin
         Files.Interaction.Handle_Key (Own, Settings, "", Key, Held, Result);
      end Press;

      --  A click in the middle of a control of the dialog.
      procedure Click (Box : Files.Rendering.Layouts.Dialogs.Preview_Button_Box) is
         Snap   : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Result : Files.Interaction.Interaction_Result;
      begin
         Assert (Box.Width > 0 and then Box.Height > 0, "the control has room");
         Files.Interaction.Apply_Input_Action
           (Own, Settings, "",
            Files.Events.Translate_Click
              (Snapshot => Snap,
               Frame    => Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH),
               X        => Box.X + Box.Width / 2,
               Y        => Box.Y + Box.Height / 2,
               Width => Width, Height => Height, Line_Height => LH),
            Guikit.Input.No_Modifiers, Result);
      end Click;

      function Place return Files.Rendering.Layouts.Dialogs.Print_Dialog_Layout is
        (Files.Rendering.Layouts.Dialogs.Calculate_Print_Dialog_Layout
           (Files.Rendering.Layouts.Calculate_Layout
              (Files.Rendering.Testing.Build_Snapshot (Own), Width, Height, LH), LH));

      function Says (Text : String) return Boolean is
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands
             (Files.Rendering.Testing.Build_Snapshot (Own), Width, Height, LH);
      begin
         return (for some Item of Frame.Text => To_String (Item.Text) = Text)
           or else (for some Item of Frame.Overlay_Text => To_String (Item.Text) = Text);
      end Says;

      procedure Show (Kind : Files.Quick_Look.Content_Kind) is
         Content : Files.Quick_Look.Quick_Look_Content;
      begin
         Content.Kind := Kind;
         Content.Name := To_Unbounded_String ("print-me.txt");
         Content.Image_Path := To_Unbounded_String (Path);
         Content.Text_Lines.Append (To_Unbounded_String ("only the first line"));
         QL.Open (Source, Content);
         Files.Controller.Open_Preview_Window (Source, Own, Settings);
      end Show;
   begin
      Printers := Files.Printing.Testing.Printers_In
        ("Laser" & ASCII.LF & "Inkjet" & ASCII.LF, "system default destination: Inkjet" & ASCII.LF);
      Assert (Printers.Names.Length in 2 and then Printers.Default = 2, "lpstat's printers and its default are read");
      Assert (Files.Printing.Testing.Printers_In ("", "no system default destination").Default = 0,
              "no printer is none");

      --  Nothing to print of an item shown by its icon.
      Show (Files.Quick_Look.Info_Content);
      Press (Guikit.Input.Key_P, Control);
      Assert (not PR.Can_Print (Own) and then not PR.Dialog (Own).Open, "an icon alone is not printed");

      Show (Files.Quick_Look.Text_Content);
      Press (Guikit.Input.Key_P, Control);
      Assert (PR.Dialog (Own).Open and then PR.Question (Own).Kind = Text_Print
              and then To_String (PR.Question (Own).Path) = Path,
              "Ctrl+P opens the dialog, which waits for the file's pages");
      Press (Guikit.Input.Key_Return);
      Assert (PR.Dialog (Own).Open and then PR.Job (Own).Kind = Not_Printable, "and prints nothing before");
      PR.Set_Answer (Own, "/another/file", Printers, (Print_Accepted, 7));
      Assert (PR.Question (Own).Kind = Text_Print, "an answer for another file is dropped");
      PR.Set_Answer (Own, Path, Printers, (Print_Accepted, 7));
      Assert (PR.Question (Own).Kind = Not_Printable and then Says ("Inkjet") and then Says ("Pages: 7"),
              "the default printer and the page count are shown");

      --  Keys: round among the printers, copies from 1, one side or both.
      Press (Guikit.Input.Key_Right);
      Assert (To_String (PR.Dialog (Own).Job.Printer) = "Laser", "Right takes the next printer, round at the end");
      Press (Guikit.Input.Key_Down);
      Press (Guikit.Input.Key_Left);
      Press (Guikit.Input.Key_Right);
      Assert (PR.Dialog (Own).Job.Copies = 2, "at least one copy");
      Press (Guikit.Input.Key_Up);
      Press (Guikit.Input.Key_Up);
      Press (Guikit.Input.Key_Right);
      Assert (PR.Dialog (Own).Job.Two_Sided, "both sides");

      --  Clicks do the same, one beside the dialog nothing.
      Click (Place.Rows (Copies_Row).Forward);
      Click (Place.Rows (Copies_Row).Back);
      Click (Place.Rows (Copies_Row).Forward);
      Click (Place.Rows (Sides_Row).Back);
      Assert (PR.Dialog (Own).Job.Copies = 3 and then not PR.Dialog (Own).Job.Two_Sided, "the row buttons step");
      Click ((X => 1, Y => Height / 2, Width => 4, Height => 4));
      Assert (PR.Dialog (Own).Open, "a click beside the dialog keeps it");
      Press (Guikit.Input.Key_Escape);
      Assert (not PR.Dialog (Own).Open and then QL.Is_Open (Own) and then PR.Job (Own).Kind = Not_Printable,
              "Escape closes the dialog alone, printing nothing");

      --  A text too long says so and is not printed.
      Press (Guikit.Input.Key_P, Control);
      PR.Set_Answer (Own, Path, Printers, (Print_Too_Long, 0));
      Click (Place.Print);
      Assert (PR.Dialog (Own).Open and then Says ("The text is longer than 1,000 pages"),
              "a text too long is refused");
      Click (Place.Cancel);
      Assert (not PR.Dialog (Own).Open, "Cancel closes the dialog");

      --  The dialog goes with the preview it prints.
      Press (Guikit.Input.Key_P, Control);
      QL.Close (Own);
      Assert (not PR.Dialog (Own).Open, "closing the preview closes the dialog");
      Show (Files.Quick_Look.Text_Content);

      --  The job, one at a time, and what became of it.
      Press (Guikit.Input.Key_P, Control);
      PR.Set_Answer (Own, Path, Printers, (Print_Accepted, 7));
      Click (Place.Print);
      Assert (not PR.Dialog (Own).Open and then PR.Job (Own).Kind = Text_Print and then not PR.Can_Print (Own)
              and then Says ("Printing on Inkjet" & Character'Val (16#E2#) & Character'Val (16#80#)
                             & Character'Val (16#A6#)),
              "Print asks for the job and says so");
      PR.Set_Outcome (Own, Print_Refused);
      Assert (PR.Has_Failed (Own) and then PR.Can_Print (Own) and then Says ("Inkjet did not take the job"),
              "a job refused is said");

      Files_Suite.Support.Disk.Reset_Root;
      --  The whole file, not what the preview read of it, a form feed a page.
      Write_File (Path, "one" & ASCII.LF & ASCII.FF & "two" & ASCII.LF & ASCII.FF & "three" & ASCII.LF);
      Assert (Files.Printing.Count_Pages (Path, Text_Print) = (Print_Accepted, 3), "all the file's pages are counted");
      Assert (Files.Printing.Count_Pages (Path & ".gone", Text_Print) = (Print_Unreadable, 0),
              "a file that is gone is unreadable");
      declare
         Job    : constant Print_Job :=
           (Path   => To_Unbounded_String (Path), Printer => To_Unbounded_String ("Laser 2"), Kind => Text_Print,
            Copies => 3, Two_Sided => True);
         Pages  : constant String := Path & ".pdf";
         Given  : Files.Types.String_Vectors.Vector;
         Wanted : Files.Types.String_Vectors.Vector;
      begin
         Assert (Files.Printing.Testing.Handed_Over (Job) = Job, "the process printing a job reads it as it was given");
         Given := Files.Printing.Testing.Arguments_Of (Job, "-pages.pdf");
         for Word of Files.Types.String_Vectors.Vector'
           [To_Unbounded_String ("-d"), To_Unbounded_String ("Laser 2"), To_Unbounded_String ("-n"),
            To_Unbounded_String ("3"), To_Unbounded_String ("-t"), To_Unbounded_String ("print-me.txt"),
            To_Unbounded_String ("-o"), To_Unbounded_String ("sides=two-sided-long-edge"),
            To_Unbounded_String ("-o"), To_Unbounded_String ("fit-to-page"), To_Unbounded_String ("./-pages.pdf")]
         loop
            Wanted.Append (Word);
         end loop;
         Assert (Given = Wanted, "lp is asked for what the dialog says");
         Assert (Files.Printing.Testing.Write_PDF (Job, 300, 420, 72, Pages) = Print_Accepted, "the pages are written");
         Assert (File_Has_Bytes (Pages, "%PDF-") and then File_Has_Bytes (Pages, "/Count 3"),
                 "as a PDF of three pages");
      end;

      --  What a program of the printing system says is read to its end, and
      --  the pipe it says it through is nobody's but its own two streams':
      --  one held open besides, by it or another child, never ends.
      if Ada.Directories.Exists ("/proc/self/fd") then
         declare
            Words : Files.Types.String_Vectors.Vector;
            Said  : Unbounded_String;
         begin
            Words.Append (To_Unbounded_String ("-c"));
            Words.Append
              (To_Unbounded_String
                 ("n=0; for f in /proc/$$/fd/*; do [ $f -ef /proc/$$/fd/1 ] && n=$((n+1)); done; echo $n; exit 3"));
            Files_Suite.Support.Assert_Equal
              (Files.Printing.Testing.Status_Of ("sh", Words, Said), 3, "its exit status is the answer");
            Files_Suite.Support.Assert_Equal
              (To_String (Said), "2" & ASCII.LF, "it holds its output and error streams alone");
         end;
      end if;
      Files_Suite.Support.Disk.Reset_Root;
   end Test_Print_Preview;
