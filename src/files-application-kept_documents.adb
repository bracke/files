with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;

package body Files.Application.Kept_Documents is
   use Ada.Strings.Unbounded;

   procedure Free is new Ada.Unchecked_Deallocation (Kept_Document, Kept_Access);

   --  A window's wish.
   type Wish is record
      Owner : Window_Key;
      Why   : Purpose;
      Path  : Unbounded_String;
      Stamp : Unbounded_String;
   end record;

   package Wish_Vectors is new Ada.Containers.Vectors (Positive, Wish);

   --  Room for a document. Two tasks take one each at most, so a third
   --  document finds room.
   type Room is record
      Item  : Kept_Access;
      Path  : Unbounded_String;
      Stamp : Unbounded_String;
      Taken : Boolean := False;
      Used  : Natural := 0;
   end record;

   type Rooms is array (1 .. 2) of Room;

   protected Keeper is
      procedure Set (Owner : Window_Key; Why : Purpose; Path : String; Stamp : String);
      procedure Clear (Owner : Window_Key; Why : Purpose);
      function Has_Wish (Why : Purpose; Path : String; Stamp : String) return Boolean;

      --  The document at Path, when no other task has it: made of Fresh when
      --  none is kept, Fresh then being what it took the place of. Null when
      --  it has to be waited for.
      procedure Take (Path : String; Stamp : String; Fresh : in out Kept_Access; Item : out Kept_Access);
      procedure Give (Item : not null Kept_Access);

      --  Take out a document nobody wants, null for none, and stop the
      --  drawing of those in work.
      procedure Take_Unwanted (Item : out Kept_Access);

      procedure Set_Box (Width : Natural; Height : Natural);
      function Box (Page : Positive) return Page_In_Box;
      function Count return Natural;
   private
      Wishes : Wish_Vectors.Vector;
      Kept   : Rooms;
      Clock  : Natural := 0;
      --  Before any preview was open: about what one has.
      Last   : Page_In_Box := (Page => 1, Width => 900, Height => 640);
   end Keeper;

   protected body Keeper is

      procedure Clear (Owner : Window_Key; Why : Purpose) is
      begin
         for Index in reverse Wishes.First_Index .. Wishes.Last_Index loop
            if Wishes (Index).Owner = Owner and then Wishes (Index).Why = Why then
               Wishes.Delete (Index);
            end if;
         end loop;
      end Clear;

      procedure Set (Owner : Window_Key; Why : Purpose; Path : String; Stamp : String) is
      begin
         Clear (Owner, Why);
         Wishes.Append (Wish'(Owner, Why, To_Unbounded_String (Path), To_Unbounded_String (Stamp)));
      end Set;

      function Has_Wish (Why : Purpose; Path : String; Stamp : String) return Boolean is
        (for some Item of Wishes => Item.Why = Why and then Item.Path = Path and then Item.Stamp = Stamp);

      function Is_Wanted (Place : Room) return Boolean is
        (for some Item of Wishes => Item.Path = Place.Path and then Item.Stamp = Place.Stamp);

      procedure Take (Path : String; Stamp : String; Fresh : in out Kept_Access; Item : out Kept_Access) is
         Chosen : Natural := 0;
      begin
         Item := null;
         for Index in Kept'Range loop
            if Kept (Index).Item /= null and then Kept (Index).Path = Path and then Kept (Index).Stamp = Stamp then
               if Kept (Index).Taken then
                  return;
               end if;
               Chosen := Index;
            end if;
         end loop;
         if Chosen = 0 then
            for Index in Kept'Range loop
               if not Kept (Index).Taken
                 and then (Chosen = 0 or else Kept (Index).Item = null
                           or else (Kept (Chosen).Item /= null and then Kept (Index).Used < Kept (Chosen).Used))
               then
                  Chosen := Index;
               end if;
            end loop;
            if Chosen = 0 then
               return;
            end if;
            declare
               Old : constant Kept_Access := Kept (Chosen).Item;
            begin
               Kept (Chosen).Item := Fresh;
               Kept (Chosen).Path := To_Unbounded_String (Path);
               Kept (Chosen).Stamp := To_Unbounded_String (Stamp);
               Fresh := Old;
            end;
         end if;
         Clock := (if Clock = Natural'Last then 1 else Clock + 1);
         Kept (Chosen).Used := Clock;
         Kept (Chosen).Taken := True;
         Item := Kept (Chosen).Item;
         --  A stop meant for whoever had it before.
         Files.Documents.Resume (Item.Document);
      end Take;

      procedure Give (Item : not null Kept_Access) is
      begin
         for Place of Kept loop
            if Place.Item = Item then
               Place.Taken := False;
            end if;
         end loop;
      end Give;

      procedure Take_Unwanted (Item : out Kept_Access) is
      begin
         Item := null;
         for Place of Kept loop
            if Place.Item /= null and then not Is_Wanted (Place) then
               if Place.Taken then
                  Files.Documents.Stop (Place.Item.Document);
               else
                  Item := Place.Item;
                  Place.Item := null;
                  return;
               end if;
            end if;
         end loop;
      end Take_Unwanted;

      procedure Set_Box (Width : Natural; Height : Natural) is
      begin
         Last := (Page => 1, Width => Width, Height => Height);
      end Set_Box;

      function Box (Page : Positive) return Page_In_Box is ((Page, Last.Width, Last.Height));

      function Count return Natural is
         Found : Natural := 0;
      begin
         for Place of Kept loop
            if Place.Item /= null then
               Found := Found + 1;
            end if;
         end loop;
         return Found;
      end Count;
   end Keeper;

   --  Close every document nobody wants.
   procedure Close_Unwanted is
      Item : Kept_Access;
   begin
      loop
         Keeper.Take_Unwanted (Item);
         exit when Item = null;
         Free (Item);
      end loop;
   end Close_Unwanted;

   procedure Want (Owner : Window_Key; Why : Purpose; Path : String; Stamp : String) is
   begin
      Keeper.Set (Owner, Why, Path, Stamp);
      Close_Unwanted;
   end Want;

   procedure Unwant (Owner : Window_Key; Why : Purpose) is
   begin
      Keeper.Clear (Owner, Why);
      Close_Unwanted;
   end Unwant;

   function Is_Wanted (Why : Purpose; Path : String; Stamp : String) return Boolean is
     (Keeper.Has_Wish (Why, Path, Stamp));

   function Take (Path : String; Stamp : String) return not null Kept_Access is
      Fresh : Kept_Access := new Kept_Document;
      Item  : Kept_Access;
   begin
      loop
         Keeper.Take (Path, Stamp, Fresh, Item);
         exit when Item /= null;
         delay 0.005;
      end loop;
      if Fresh /= null then
         Free (Fresh);
      end if;
      return Item;
   end Take;

   procedure Give (Item : not null Kept_Access) is
   begin
      Keeper.Give (Item);
      Close_Unwanted;
   end Give;

   procedure Note_Box (Width : Natural; Height : Natural) is
   begin
      Keeper.Set_Box (Width, Height);
   end Note_Box;

   function Likely_Shown (Page : Positive) return Page_In_Box is (Keeper.Box (Page));

   function Kept_Count return Natural is (Keeper.Count);

end Files.Application.Kept_Documents;
