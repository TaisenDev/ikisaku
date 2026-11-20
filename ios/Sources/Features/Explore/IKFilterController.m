#import "IKFilterController.h"
#import "IKTheme.h"
#import "IKManga.h"
#import "IKStore.h"
#import "IKAPI.h"
#import "IKPreferencesController.h"


static NSString *IKFilterFields(NSUInteger nestedGroups) {
    NSMutableString *fields=[NSMutableString stringWithString:@"... on HeaderFilter { name } ... on SeparatorFilter { name } ... on CheckBoxFilter { name cbDefault: default } ... on SelectFilter { name selDefault: default values } ... on TextFilter { name textDefault: default } ... on TriStateFilter { name triDefault: default } ... on SortFilter { name sortDefault: default { index ascending } values }"];
    if(nestedGroups)[fields appendFormat:@" ... on GroupFilter { name groupFilters: filters { __typename %@ } }",IKFilterFields(nestedGroups-1)];
    else [fields appendString:@" ... on GroupFilter { name }"];
    return fields;
}

static NSArray *IKNormalizeFilters(NSArray *raw) {
    NSMutableArray *normalized=[NSMutableArray new];
    [raw enumerateObjectsUsingBlock:^(NSDictionary *item,NSUInteger index,BOOL *stop){
        NSString *type=IKString(item[@"__typename"]);NSMutableDictionary *filter=[@{@"type":type,@"name":IKString(item[@"name"]),@"position":@(index)} mutableCopy];
        NSString *defaultKey=@{@"CheckBoxFilter":@"cbDefault",@"SelectFilter":@"selDefault",@"TextFilter":@"textDefault",@"TriStateFilter":@"triDefault",@"SortFilter":@"sortDefault"}[type];
        if(defaultKey&&item[defaultKey])filter[@"default"]=item[defaultKey];
        if(item[@"values"])filter[@"values"]=item[@"values"];
        if([type isEqual:@"GroupFilter"]){NSArray *children=IKArray(item[@"groupFilters"]);filter[@"filters"]=IKNormalizeFilters(children);}
        [normalized addObject:filter];
    }];
    return normalized;
}

@interface IKChoiceController : IKTableController
@property (strong) NSArray *options;
@property (assign) NSInteger selected;
@property (copy) void (^choose)(NSInteger);
@end
@implementation IKChoiceController
- (void)viewDidLoad {[super viewDidLoad];IKStyleTable(self.tableView);self.tableView.rowHeight=48;}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.options.count;}
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)ip{UITableViewCell*c=[t dequeueReusableCellWithIdentifier:@"choice"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"choice"];IKStyleCell(c);c.textLabel.text=IKString(self.options[ip.row]);c.accessoryType=ip.row==self.selected?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;return c;}
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)ip {[self.navigationController popViewControllerAnimated:YES];if(self.choose)self.choose(ip.row);}
@end

@interface IKFilterController ()
@property(strong) NSDictionary *source;
@property(strong) NSMutableArray *rows;
@property(strong) NSMutableDictionary *changes;
@end
@implementation IKFilterController
- (instancetype)initSource:(NSDictionary*)s {if((self=[super initWithStyle:UITableViewStyleGrouped])){self.source=s;self.changes=[NSMutableDictionary new];self.rows=[NSMutableArray new];for(NSDictionary*c in [[IKStore shared]filters:s[@"id"]])[self importChange:c path:@[]];}return self;}
- (NSString*)key:(NSArray*)path {NSMutableArray*a=[NSMutableArray new];for(NSNumber*n in path)[a addObject:n.stringValue];return [a componentsJoinedByString:@"/"];}
- (void)importChange:(NSDictionary*)c path:(NSArray*)parent {NSArray*p=[parent arrayByAddingObject:c[@"position"]?:@0];if(c[@"groupChange"])[self importChange:c[@"groupChange"] path:p];else{NSMutableDictionary*d=[c mutableCopy];[d removeObjectForKey:@"position"];self.changes[[self key:p]]=@{@"path":p,@"change":d};}}
- (void)viewDidLoad {[super viewDidLoad];self.title=@"Filtros de búsqueda";IKStyleTable(self.tableView);self.tableView.rowHeight=52;self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Aplicar" style:UIBarButtonItemStyleDone target:self action:@selector(apply)];self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithTitle:@"Restablecer" style:UIBarButtonItemStylePlain target:self action:@selector(reset)];NSString *query=[NSString stringWithFormat:@"query($sourceID: LongString!) { source(id: $sourceID) { filters { __typename %@ } } }",IKFilterFields(3)];[[IKAPI shared]graphql:query variables:@{@"sourceID":IKString(self.source[@"sourceId"])} completion:^(NSDictionary*d,NSError*e){if(e){IKAlert(self,@"Filtros",e.localizedDescription);return;}NSDictionary *source=IKDictionary(d[@"source"]);[self addRows:IKNormalizeFilters(IKArray(source[@"filters"])) path:@[]];[self.tableView reloadData];}];}
- (void)addRows:(NSArray*)filters path:(NSArray*)parent { [filters enumerateObjectsUsingBlock:^(NSDictionary *raw,NSUInteger index,BOOL *stop){NSMutableDictionary *f=[raw mutableCopy];f[@"position"]=@(index);NSArray*p=[parent arrayByAddingObject:f[@"position"]];[self.rows addObject:@{@"filter":f,@"path":p}];if([f[@"type"]isEqual:@"GroupFilter"])[self addRows:IKArray(f[@"filters"]) path:p];}];}
- (NSString*)field:(NSString*)type {return @{@"CheckBoxFilter":@"checkBoxState",@"SelectFilter":@"selectState",@"TextFilter":@"textState",@"TriStateFilter":@"triState",@"SortFilter":@"sortState"}[type];}
- (id)value:(NSDictionary*)row {NSDictionary*f=row[@"filter"];id v=self.changes[[self key:row[@"path"]]][@"change"][[self field:f[@"type"]]?:@""];if(!v)v=f[@"default"];return v==[NSNull null]?nil:v;}
- (void)change:(id)value row:(NSDictionary*)row {NSString*k=[self field:row[@"filter"][@"type"]];if(!k)return;self.changes[[self key:row[@"path"]]]=@{@"path":row[@"path"],@"change":@{k:value}};[self.tableView reloadData];}
- (NSString*)description:(NSDictionary*)row {NSDictionary*f=row[@"filter"];NSString*t=f[@"type"];id v=[self value:row];if([t isEqual:@"CheckBoxFilter"])return [v boolValue]?@"Sí":@"No";if([t isEqual:@"TriStateFilter"])return @{@"INCLUDE":@"Incluir",@"EXCLUDE":@"Excluir",@"IGNORE":@"Ignorar"}[IKString(v)]?:@"Ignorar";if([t isEqual:@"SelectFilter"]){NSArray*a=IKArray(f[@"values"]);NSInteger i=[v integerValue];return i>=0&&i<(NSInteger)a.count?a[i]:@"";}if([t isEqual:@"SortFilter"]){NSArray*a=IKArray(f[@"values"]);NSDictionary*d=IKDictionary(v);NSInteger i=[d[@"index"]integerValue];return i>=0&&i<(NSInteger)a.count?[NSString stringWithFormat:@"%@ %@",a[i],[d[@"ascending"]boolValue]?@"↑":@"↓"]:@"Predeterminado";}return [t isEqual:@"TextFilter"]?IKString(v):@"";}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.rows.count;}
- (NSString*)tableView:(UITableView*)t titleForFooterInSection:(NSInteger)s{return @"Estos filtros se guardan por fuente en este iPad y se envían con cada búsqueda. No cambian la configuración de Aidoku.";}
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)ip {UITableViewCell*c=[t dequeueReusableCellWithIdentifier:@"filter"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"filter"];IKStyleCell(c);NSDictionary*r=self.rows[ip.row],*f=r[@"filter"];BOOL edit=[self field:f[@"type"]]!=nil;c.textLabel.text=IKString(f[@"name"]);c.textLabel.font=edit?[UIFont systemFontOfSize:15]:[UIFont boldSystemFontOfSize:13];c.textLabel.textColor=edit?IKText():IKAccent();c.detailTextLabel.text=[self description:r];c.detailTextLabel.font=[UIFont systemFontOfSize:13];c.accessoryType=edit?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;c.indentationLevel=MAX(0,(NSInteger)IKArray(r[@"path"]).count-1);c.selectionStyle=edit?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;return c;}
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)ip {
    [t deselectRowAtIndexPath:ip animated:YES];NSDictionary*r=self.rows[ip.row],*f=r[@"filter"];NSString*type=f[@"type"];id v=[self value:r];
    if([type isEqual:@"CheckBoxFilter"]){[self change:@(![v boolValue]) row:r];return;}
    if([type isEqual:@"TriStateFilter"]){NSArray*a=@[@"IGNORE",@"INCLUDE",@"EXCLUDE"];NSUInteger i=[a indexOfObject:IKString(v)];[self change:a[i==NSNotFound?1:(i+1)%3] row:r];return;}
    if([type isEqual:@"TextFilter"]){UIAlertController*a=[UIAlertController alertControllerWithTitle:f[@"name"] message:nil preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField*field){field.text=IKString(v);field.autocapitalizationType=UITextAutocapitalizationTypeNone;}];[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Guardar" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self change:a.textFields.firstObject.text?:@"" row:r];}]];[self presentViewController:a animated:YES completion:nil];return;}
    if([type isEqual:@"SelectFilter"]||[type isEqual:@"SortFilter"]){BOOL sort=[type isEqual:@"SortFilter"];IKChoiceController*c=[IKChoiceController new];c.title=f[@"name"];c.options=IKArray(f[@"values"]);c.selected=sort?[IKDictionary(v)[@"index"]integerValue]:[v integerValue];c.choose=^(NSInteger i){if(!sort){[self change:@(i) row:r];return;}UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Orden" message:nil preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Ascendente" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self change:@{@"index":@(i),@"ascending":@YES} row:r];}]];[a addAction:[UIAlertAction actionWithTitle:@"Descendente" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self change:@{@"index":@(i),@"ascending":@NO} row:r];}]];[self presentViewController:a animated:YES completion:nil];};[self.navigationController pushViewController:c animated:YES];}
}
- (void)reset {[self.changes removeAllObjects];[[IKStore shared]saveFilters:@[] source:self.source[@"id"]];[[NSUserDefaults standardUserDefaults]setBool:YES forKey:@"filtersChanged"];[self.tableView reloadData];}
- (void)apply {NSMutableArray*out=[NSMutableArray new];for(NSDictionary*d in self.changes.allValues){NSArray*p=d[@"path"];NSMutableDictionary*c=[d[@"change"]mutableCopy];c[@"position"]=p.lastObject;for(NSInteger i=p.count-2;i>=0;i--)c=[@{@"position":p[i],@"groupChange":c}mutableCopy];[out addObject:c];}[[IKStore shared]saveFilters:out source:self.source[@"id"]];[[NSUserDefaults standardUserDefaults]setBool:YES forKey:@"filtersChanged"];[self.navigationController popViewControllerAnimated:YES];}
@end

@interface IKPreferencesController ()
@property(strong)NSDictionary*source;
@property(strong)NSArray*items;
@end
@implementation IKPreferencesController
- (instancetype)initSource:(NSDictionary*)s {if((self=[super initWithStyle:UITableViewStyleGrouped]))self.source=s;return self;}
- (void)viewDidLoad {[super viewDidLoad];self.title=@"Preferencias de fuente";IKStyleTable(self.tableView);self.items=@[];[self.tableView reloadData];}
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.items.count;}
- (NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)s{return self.source[@"name"];}
- (NSString*)tableView:(UITableView*)t titleForFooterInSection:(NSInteger)s{return @"Las preferencias internas pertenecen al motor compartido. Para mantener Suwayomi sin datos ni cambios por dispositivo, Ikisaku no las consulta ni las modifica.";}
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)ip {UITableViewCell*c=[t dequeueReusableCellWithIdentifier:@"preference"];if(!c)c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"preference"];IKStyleCell(c);NSDictionary*p=self.items[ip.row];c.textLabel.text=IKString(p[@"title"]);id value=p[@"value"];if(!value||value==[NSNull null])value=p[@"default"];NSString*text=IKString(value);if([p[@"type"]isEqual:@"SwitchPreference"]||[p[@"type"]isEqual:@"CheckBoxPreference"])text=[value boolValue]?@"Activado":@"Desactivado";NSArray*values=IKArray(p[@"entryValues"]);NSUInteger i=[values indexOfObject:IKString(value)];if(i!=NSNotFound&&i<IKArray(p[@"entries"]).count)text=p[@"entries"][i];if([value isKindOfClass:[NSArray class]])text=[value componentsJoinedByString:@", "];NSString*title=[IKString(p[@"title"])lowercaseString];if([title containsString:@"password"]||[title containsString:@"contraseña"]||[title containsString:@"token"])text=@"••••••";c.detailTextLabel.text=[NSString stringWithFormat:@"%@%@%@",text,text.length&&IKString(p[@"summary"]).length?@" · ":@"",IKString(p[@"summary"])];c.detailTextLabel.numberOfLines=2;c.selectionStyle=UITableViewCellSelectionStyleNone;return c;}
@end
