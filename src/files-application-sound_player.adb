with Ada.Containers.Ordered_Maps;
with Ada.Strings.Unbounded;
with Audiolib.Playback;
with Files.Application.Film_Subtitles;
with Files.Diagnostics;
with Imagelib;
with Videolib.Frames;
with Videolib.Players;

package body Files.Application.Sound_Player is
   use Ada.Strings.Unbounded;
   use Files.Sound_Types;
   use type Audiolib.Frame_Count;
   use type Audiolib.Status_Code;
   use type Videolib.Status_Code;
   use type Videolib.Tick;

   --  How often the player looks for an order and says how far it has got.
   Turn : constant Duration := 0.02;

   --  The same while a film plays, whose pictures are to be shown in time.
   Film_Turn : constant Duration := 0.004;

   --  How long audiolib's player may take to obey a seek: until then it says
   --  the place it was at.
   Settling : constant Duration := 0.03;

   package Order_Maps is new Ada.Containers.Ordered_Maps (Window_Key, Sound_Order);

   --  What the windows and the playing task share.
   protected Desk is
      procedure Put (Owner : Window_Key; Order : Sound_Order; Report : out Sound_Report);
      procedure Forget (Owner : Window_Key);

      --  The order to carry out now: Fresh when it was not taken before.
      --  One for a film is left to what plays films, and a music file's to
      --  what plays those: Other then.
      procedure Take
        (Film : Boolean; Other : out Boolean; Fresh : out Boolean; Owner : out Window_Key; Order : out Sound_Order);

      --  What became of the order taken last; dropped once there is another.
      procedure Note (State : Sound_State; Position : Natural);

      --  Show another picture of the film played.
      procedure Show (Picture : Film_Pictures.Picture);

      --  The picture shown now for an order of Owner's, and which one it is;
      --  Number is kept when there is none newer.
      procedure Look
        (Owner : Window_Key; Serial : Natural; Number : in out Natural; Picture : in out Film_Pictures.Picture);

      function Waiting return Boolean;

      --  Whether what waits is a film.
      function Is_Film return Boolean;
   private
      --  Every window's last order, so that one is carried out once.
      Orders  : Order_Maps.Map;
      --  The window whose sound is the player's, 0 for none, what it asked
      --  for, and whether the player has yet to look at that.
      Current : Window_Key := 0;
      Now     : Sound_Order;
      Is_New  : Boolean := False;
      Said    : Sound_Report;
      --  The film's picture, and how many there have been.
      Shown   : Film_Pictures.Picture;
      Count   : Natural := 0;
   end Desk;

   protected body Desk is
      procedure Put (Owner : Window_Key; Order : Sound_Order; Report : out Sound_Report) is
         Place : constant Order_Maps.Cursor := Orders.Find (Owner);
         Known : constant Boolean :=
           Order_Maps.Has_Element (Place)
           and then Orders (Place).Serial = Order.Serial
           and then Orders (Place).Path = Order.Path;
      begin
         if not Known then
            Orders.Include (Owner, Order);
            if Order.Playing or else Owner = Current then
               --  Of another film, or from before it was moved.
               if Owner /= Current or else Order.Path /= Now.Path or else Order.Seeks /= Now.Seeks then
                  Shown := (others => <>);
               end if;
               Current := Owner;
               Now := Order;
               Is_New := True;
               Said := (Serial => Order.Serial, State => Starting, Position => Order.From);
            end if;
         end if;
         Report := (if Owner = Current then Said else (Serial => Order.Serial, State => Silent, Position => 0));
      end Put;

      procedure Forget (Owner : Window_Key) is
      begin
         Orders.Exclude (Owner);
         if Owner = Current then
            Current := 0;
            Now := (others => <>);
            Shown := (others => <>);
            Is_New := True;
         end if;
      end Forget;

      procedure Take
        (Film : Boolean; Other : out Boolean; Fresh : out Boolean; Owner : out Window_Key; Order : out Sound_Order) is
      begin
         Other := Is_New and then Now.Film /= Film;
         Fresh := Is_New and then not Other;
         Owner := Current;
         Order := Now;
         Is_New := Other;
      end Take;

      procedure Note (State : Sound_State; Position : Natural) is
      begin
         if not Is_New and then Current /= 0 then
            Said := (Serial => Now.Serial, State => State, Position => Position);
         end if;
      end Note;

      procedure Show (Picture : Film_Pictures.Picture) is
      begin
         if not Is_New and then Current /= 0 and then Picture.Width > 0 then
            Shown := Picture;
            Count := (if Count = Natural'Last then 1 else Count + 1);
         end if;
      end Show;

      procedure Look
        (Owner : Window_Key; Serial : Natural; Number : in out Natural; Picture : in out Film_Pictures.Picture) is
      begin
         if Owner = Current and then Serial = Now.Serial and then Shown.Width > 0 then
            Number := Count;
            Picture := Shown;
         end if;
      end Look;

      function Waiting return Boolean is (Is_New);

      function Is_Film return Boolean is (Now.Film);
   end Desk;

   --  The gain a volume is: as loudness is heard, half way is half as loud.
   function Gain_Of (Volume : Volume_Percent) return Long_Float is
     ((Long_Float (Volume) / Long_Float (Full_Volume)) ** 2);

   --  Play what is ordered until it ends or nothing is to be heard.
   procedure Play is
      Sound  : Audiolib.Playback.Player;
      Owner  : Window_Key;
      Order  : Sound_Order;
      Fresh  : Boolean;
      Other  : Boolean;
      --  The sound open, and the place it was last moved to.
      Opened : Boolean := False;
      Of_Key : Window_Key := 0;
      Path   : Unbounded_String;
      Seeks  : Natural := 0;

      procedure Go_To (Position : Natural) is
      begin
         Audiolib.Playback.Seek
           (Sound,
            Audiolib.Frame_Count (Position) * Audiolib.Frame_Count (Audiolib.Playback.Sample_Rate (Sound)) / 1_000);
         delay Settling;
      end Go_To;

      --  Open the file ordered and have it heard from where it was; silent
      --  until it is there.
      procedure Begin_Sound is
         Status : Audiolib.Status_Code;
      begin
         Audiolib.Playback.Set_Volume (Sound, (if Order.From = 0 then Gain_Of (Order.Volume) else 0.0));
         --  Counted as a read: a file of a host gone silent holds up no end.
         Reader_Work.Start_Read;
         begin
            Audiolib.Playback.Play_File (Sound, To_String (Order.Path), Status, Name_Shown => "files");
         exception
            when others =>
               Reader_Work.End_Read;
               raise;
         end;
         Reader_Work.End_Read;
         Opened := Status = Audiolib.Ok;
         Of_Key := Owner;
         Path := Order.Path;
         if Opened and then Order.From > 0 then
            Go_To (Order.From);
            Audiolib.Playback.Set_Volume (Sound, Gain_Of (Order.Volume));
         end if;
      end Begin_Sound;

      function Position return Natural is
         Rate : constant Audiolib.Frame_Count := Audiolib.Frame_Count (Audiolib.Playback.Sample_Rate (Sound));
      begin
         return
           (if Rate = 0 then 0
            else Natural
              (Audiolib.Frame_Count'Min
                 (Audiolib.Playback.Position (Sound) * 1_000 / Rate, Audiolib.Frame_Count (Natural'Last))));
      end Position;
   begin
      loop
         Desk.Take (Film => False, Other => Other, Fresh => Fresh, Owner => Owner, Order => Order);
         exit when Other;
         if Fresh then
            exit when not Order.Playing;
            if not Opened or else Owner /= Of_Key or else Path /= Order.Path then
               Begin_Sound;
            else
               Audiolib.Playback.Set_Volume (Sound, Gain_Of (Order.Volume));
               if Seeks /= Order.Seeks then
                  Go_To (Order.From);
               end if;
            end if;
            Seeks := Order.Seeks;
         end if;
         case Audiolib.Playback.State (Sound) is
            when Audiolib.Playback.Playing | Audiolib.Playback.Paused =>
               Desk.Note (Sounding, Position);
            when Audiolib.Playback.Ended =>
               Desk.Note (Ended, 0);
               exit;
            when Audiolib.Playback.Idle | Audiolib.Playback.Failed =>
               Desk.Note (Failed, 0);
               exit;
         end case;
         delay Turn;
      end loop;
      Audiolib.Playback.Stop (Sound);
   end Play;

   --  Play the film ordered, its pictures put on the desk as they are due,
   --  until it ends or nothing is to be seen. It is moved by opening it
   --  where it is to go on, or to the place exactly while it is open.
   procedure Play_Film is
      Film   : Videolib.Players.Player;
      Owner  : Window_Key;
      Order  : Sound_Order;
      Fresh  : Boolean;
      Other  : Boolean;
      Opened : Boolean := False;
      Of_Key : Window_Key := 0;
      Path   : Unbounded_String;
      Seeks  : Natural := 0;
      --  The film's pictures shown so far.
      Seen   : Natural := 0;
      --  Whether its subtitles were asked for.
      Words  : Boolean := False;
      Status : Videolib.Status_Code;

      function Gain return Videolib.Players.Gain_Percent is
        (Natural (Long_Float (Videolib.Players.Gain_Percent'Last) * Gain_Of (Order.Volume)));

      function Place return Videolib.Tick is (Videolib.Tick (Order.From) * 1_000_000);

      procedure Begin_Film is
      begin
         --  Counted as a read, as a music file is.
         Reader_Work.Start_Read;
         begin
            Videolib.Players.Play_File
              (Film, To_String (Order.Path), Status,
               Name_Shown       => "files",
               Initial_Gain     => Gain,
               Initial_Position => Place,
               Drop_Late_Frames => True);
         exception
            when others =>
               Reader_Work.End_Read;
               raise;
         end;
         Reader_Work.End_Read;
         Opened := Status = Videolib.Ok;
         Of_Key := Owner;
         Path := Order.Path;
         Seen := 0;
         Words := False;
      end Begin_Film;

      procedure Draw_Words (Image : in out Imagelib.Image) is
         Drawn  : Boolean;
         Result : Videolib.Status_Code;
      begin
         Videolib.Players.Draw_Subtitles (Film, Image, Drawn, Result);
      end Draw_Words;

      --  Have the subtitles shown as it was ordered.
      procedure Follow_Subtitles is
      begin
         if Order.Subtitles /= Words then
            Words := Order.Subtitles;
            if Words then
               Film_Subtitles.Show (Film, To_String (Path));
            else
               Videolib.Players.Hide_Subtitles (Film);
            end if;
         end if;
      end Follow_Subtitles;

      procedure Show_Due is
         Number : constant Natural := Videolib.Players.Serial (Film);
         Frame  : Videolib.Frames.Frame;
      begin
         if Number /= Seen then
            Videolib.Players.Current_Frame (Film, Frame, Seen);
            Desk.Show
              (if Videolib.Players."=" (Videolib.Players.Subtitles (Film), Videolib.Players.Shown)
               then Film_Pictures.Picture_Of (Frame, Draw_Words'Access)
               else Film_Pictures.Picture_Of (Frame));
         end if;
      end Show_Due;

      function Position return Natural is
        (Natural
           (Videolib.Tick'Max
              (0, Videolib.Tick'Min (Videolib.Players.Position (Film) / 1_000_000, Videolib.Tick (Natural'Last)))));
   begin
      loop
         Desk.Take (Film => True, Other => Other, Fresh => Fresh, Owner => Owner, Order => Order);
         exit when Other;
         if Fresh then
            exit when not Order.Playing;
            if not Opened or else Owner /= Of_Key or else Path /= Order.Path then
               Begin_Film;
            else
               Videolib.Players.Apply (Film, Videolib.Players.Change_Gain, Status, Volume => Gain);
               if Seeks /= Order.Seeks then
                  Videolib.Players.Apply (Film, Videolib.Players.Seek_Exact, Status, Position => Place);
               end if;
            end if;
            Seeks := Order.Seeks;
            if Opened then
               Follow_Subtitles;
            end if;
         end if;
         Show_Due;
         case Videolib.Players.State (Film) is
            when Videolib.Players.Playing | Videolib.Players.Paused =>
               Desk.Note (Sounding, Position);
            when Videolib.Players.Ended =>
               Desk.Note (Ended, 0);
               exit;
            when Videolib.Players.Idle | Videolib.Players.Failed =>
               Desk.Note (Failed, 0);
               exit;
         end case;
         delay Film_Turn;
      end loop;
      Videolib.Players.Stop (Film);
   end Play_Film;

   task Worker is
      entry Wake;
   end Worker;

   task body Worker is
   begin
      loop
         select
            accept Wake;
         or
            terminate;
         end select;
         while Desk.Waiting loop
            begin
               if Desk.Is_Film then
                  Play_Film;
               else
                  Play;
               end if;
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.Application.Sound_Player");
                  Desk.Note (Failed, 0);
            end;
         end loop;
      end loop;
   end Worker;

   --  Wake the task where it waits; one that plays looks by itself. A wake-up
   --  missed as it returns to waiting is made up for by the next poll.
   procedure Kick is
   begin
      if Desk.Waiting then
         select
            Worker.Wake;
         else
            null;
         end select;
      end if;
   end Kick;

   procedure Follow
     (Owner  : Window_Key;
      Order  : Sound_Order;
      Report : out Sound_Report) is
   begin
      Report := (others => <>);
      if Order.Serial > 0 then
         Desk.Put (Owner, Order, Report);
         Kick;
      end if;
   end Follow;

   procedure Take_Picture
     (Owner   : Window_Key;
      Order   : Sound_Order;
      View    : in out Film_Pictures.Film_View;
      Changed : out Boolean)
   is
      Number : Natural := View.Number;
   begin
      Desk.Look (Owner, Order.Serial, Number, View.Shown);
      Changed := Number /= View.Number;
      if Changed then
         View.Number := Number;
         --  Paused, it stays the picture of its place.
         View.Is_Read := True;
         View.Is_Draft := False;
         View.Seeks := Order.Seeks;
      end if;
   end Take_Picture;

   procedure Release (Owner : Window_Key) is
   begin
      Desk.Forget (Owner);
      Kick;
   end Release;

end Files.Application.Sound_Player;
