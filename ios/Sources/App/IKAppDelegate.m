#import "IKAppDelegate.h"
#import "IKTheme.h"
#import "IKManga.h"
#import "IKStore.h"
#import "IKAPI.h"
#import "IKImageView.h"
#import "IKSync.h"
#import "IKCollectionController.h"
#import "IKLibraryController.h"
#import "IKFeedController.h"
#import "IKExtensionsController.h"
#import "IKMoreController.h"
#import "IKSettingsController.h"
#import "IKDetailController.h"
#import "IKFilterController.h"

#import <mach/mach.h>

@implementation IKAppDelegate
- (BOOL)application:(UIApplication*)app didFinishLaunchingWithOptions:(NSDictionary*)options {
    [self importLocalConnection];
    self.window=[[UIWindow alloc]initWithFrame:[UIScreen mainScreen].bounds];self.window.tintColor=IKAccent();self.window.backgroundColor=IKBackground();
    [[UIApplication sharedApplication]setStatusBarStyle:UIStatusBarStyleLightContent];
    NSArray*roots=@[[IKLibraryController new],[[IKFeedController alloc]initHistory:NO],[[IKFeedController alloc]initHistory:YES],[[IKExtensionsController alloc]initBrowse],[IKMoreController new]];
    NSArray*titles=@[@"Biblioteca",@"Actualizaciones",@"Historial",@"Explorar",@"Más"],*icons=@[@"library",@"updates",@"history",@"explore",@"more"];
    NSMutableArray*controllers=[NSMutableArray new];for(NSUInteger i=0;i<roots.count;i++){
        UIViewController*root=roots[i];root.title=titles[i];UINavigationController*n=[[UINavigationController alloc]initWithRootViewController:root];n.navigationBar.barStyle=UIBarStyleBlack;n.navigationBar.barTintColor=IKHeader();n.navigationBar.tintColor=IKAccent();n.navigationBar.translucent=NO;n.navigationBar.titleTextAttributes=@{NSForegroundColorAttributeName:IKText(),NSFontAttributeName:[UIFont boldSystemFontOfSize:18]};n.tabBarItem=[[UITabBarItem alloc]initWithTitle:titles[i] image:IKIcon(icons[i]) tag:i];[n.tabBarItem setTitleTextAttributes:@{NSForegroundColorAttributeName:IKMuted(),NSFontAttributeName:[UIFont systemFontOfSize:11]} forState:UIControlStateNormal];[n.tabBarItem setTitleTextAttributes:@{NSForegroundColorAttributeName:IKAccent()} forState:UIControlStateSelected];[controllers addObject:n];
    }
    self.tabs=[UITabBarController new];self.tabs.viewControllers=controllers;self.tabs.tabBar.barStyle=UIBarStyleBlack;self.tabs.tabBar.barTintColor=IKSurface();self.tabs.tabBar.tintColor=IKAccent();self.tabs.tabBar.translucent=NO;self.window.rootViewController=self.tabs;[self.window makeKeyAndVisible];
    [[NSNotificationCenter defaultCenter]addObserver:self selector:@selector(updateBadge) name:@"IKChanged" object:nil];[self updateBadge];
    [self configureBackgroundFetch];if([[NSUserDefaults standardUserDefaults]boolForKey:@"notifyUpdates"])[app registerUserNotificationSettings:[UIUserNotificationSettings settingsForTypes:UIUserNotificationTypeAlert|UIUserNotificationTypeBadge|UIUserNotificationTypeSound categories:nil]];
    if(options[UIApplicationLaunchOptionsLocalNotificationKey])self.tabs.selectedIndex=1;
    NSURL*url=options[UIApplicationLaunchOptionsURLKey];if(url)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{[self handleURL:url];});return YES;
}
- (void)importLocalConnection {
    NSUserDefaults*p=[NSUserDefaults standardUserDefaults];
    if([[[NSBundle mainBundle]objectForInfoDictionaryKey:@"IKDevelopmentBuild"]boolValue]){
        NSString*tokenPath=[IKDataDirectory()stringByAppendingPathComponent:@"bridge-token.local"];
        NSString*token=[NSString stringWithContentsOfFile:tokenPath encoding:NSUTF8StringEncoding error:NULL];
        token=[token stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if(token.length>=24&&token.length<=256){[p setObject:token forKey:@"bridgeToken"];[p synchronize];[[NSFileManager defaultManager]removeItemAtPath:tokenPath error:NULL];}
        NSString*urlPath=[IKDataDirectory()stringByAppendingPathComponent:@"bridge-url.local"];
        NSString*value=[NSString stringWithContentsOfFile:urlPath encoding:NSUTF8StringEncoding error:NULL];
        NSURLComponents*c=value.length?[NSURLComponents componentsWithString:value]:nil;
        if([c.scheme.lowercaseString isEqual:@"https"]&&c.host.length&&!c.user.length&&!c.password.length&&!c.query.length&&!c.fragment.length){[p setObject:c.string forKey:@"bridgeURL"];[p synchronize];[[NSFileManager defaultManager]removeItemAtPath:urlPath error:NULL];}
    }
    NSString*path=[IKDataDirectory()stringByAppendingPathComponent:@"connection.local.json"];
    NSData*raw=[NSData dataWithContentsOfFile:path];if(!raw)return;
    NSDictionary*d=IKDictionary([NSJSONSerialization JSONObjectWithData:raw options:0 error:NULL]);
    NSURL*url=[NSURL URLWithString:IKString(d[@"bridgeURL"])];
    if(url.host&&([url.scheme isEqual:@"http"]||[url.scheme isEqual:@"https"])){
        [p setObject:d[@"bridgeURL"]forKey:@"bridgeURL"];
        [p setObject:IKString(d[@"bridgeToken"])forKey:@"bridgeToken"];
        for(NSDictionary*r in IKArray(d[@"repositories"]))[[IKStore shared]addRepository:r];
        for(NSString*k in @[@"autoCheck",@"notifyUpdates",@"checkInterval"])if(d[k])[p setObject:d[k]forKey:k];
        [p synchronize];[[NSFileManager defaultManager]removeItemAtPath:path error:NULL];
    }
}
- (void)configureBackgroundFetch {BOOL enabled=[[NSUserDefaults standardUserDefaults]boolForKey:@"autoCheck"];[[UIApplication sharedApplication]setMinimumBackgroundFetchInterval:enabled?UIApplicationBackgroundFetchIntervalMinimum:UIApplicationBackgroundFetchIntervalNever];}
- (BOOL)checkDue {NSUserDefaults*p=[NSUserDefaults standardUserDefaults];if(![p boolForKey:@"autoCheck"]||![[IKAPI shared]baseURL].length||![[IKStore shared]library].count)return NO;NSDate*last=[p objectForKey:@"lastCheck"];double interval=[p doubleForKey:@"checkInterval"];if(interval<3600)interval=86400;return !last||-[last timeIntervalSinceNow]>=interval;}
- (void)applicationDidBecomeActive:(UIApplication*)app {[self configureBackgroundFetch];if([self checkDue]&&![IKSync shared].running)[[IKSync shared]startLimit:0 completion:nil];}
- (void)application:(UIApplication*)app performFetchWithCompletionHandler:(void(^)(UIBackgroundFetchResult))completion {if(![self checkDue]||[IKSync shared].running){completion(UIBackgroundFetchResultNoData);return;}__block BOOL finished=NO;[[IKSync shared]startLimit:5 completion:^(NSInteger added){if(finished)return;finished=YES;completion(added>0?UIBackgroundFetchResultNewData:UIBackgroundFetchResultNoData);}];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(!finished)[[IKSync shared]cancel];});}
- (void)sendTestNotification {UIApplication*app=[UIApplication sharedApplication];if(!(app.currentUserNotificationSettings.types&UIUserNotificationTypeAlert)){[[NSUserDefaults standardUserDefaults]setBool:YES forKey:@"pendingNotificationTest"];[app registerUserNotificationSettings:[UIUserNotificationSettings settingsForTypes:UIUserNotificationTypeAlert|UIUserNotificationTypeBadge|UIUserNotificationTypeSound categories:nil]];return;}for(UILocalNotification*old in app.scheduledLocalNotifications)if([old.userInfo[@"kind"]isEqual:@"test"])[app cancelLocalNotification:old];UILocalNotification*n=[UILocalNotification new];n.fireDate=[NSDate dateWithTimeIntervalSinceNow:30];n.alertBody=@"Ikisaku: las notificaciones del iPad están funcionando.";n.alertAction=@"Abrir";n.soundName=UILocalNotificationDefaultSoundName;n.applicationIconBadgeNumber=[[IKStore shared]updateCount];n.userInfo=@{@"kind":@"test"};[app scheduleLocalNotification:n];UINavigationController*nav=self.tabs.selectedViewController;IKAlert(nav.visibleViewController,@"Notificación de prueba",@"Se enviará en 30 segundos. Sal a la pantalla de inicio para verla como aviso del iPad.");}
- (void)application:(UIApplication*)app didRegisterUserNotificationSettings:(UIUserNotificationSettings*)settings {if([[NSUserDefaults standardUserDefaults]boolForKey:@"pendingNotificationTest"]){[[NSUserDefaults standardUserDefaults]setBool:NO forKey:@"pendingNotificationTest"];if(settings.types&UIUserNotificationTypeAlert)[self sendTestNotification];else {UINavigationController*n=self.tabs.selectedViewController;IKAlert(n.visibleViewController,@"Avisos desactivados",@"Permite las notificaciones de Ikisaku en los Ajustes del iPad para recibir avisos.");}}}
- (void)updateBadge {NSUInteger count=[[IKStore shared]updateCount];UINavigationController*n=self.tabs.viewControllers[1];n.tabBarItem.badgeValue=count?[NSString stringWithFormat:count>99?@"99+":@"%lu",(unsigned long)count]:nil;if([[NSUserDefaults standardUserDefaults]boolForKey:@"notifyUpdates"])[UIApplication sharedApplication].applicationIconBadgeNumber=count;}
- (void)applicationDidReceiveMemoryWarning:(UIApplication*)app {[IKImageView clearMemory];}
- (void)applicationWillResignActive:(UIApplication*)app {[[NSUserDefaults standardUserDefaults]synchronize];}
- (void)applicationDidEnterBackground:(UIApplication*)app {[self notificationTrace:@"background" notification:nil];}
- (void)notificationTrace:(NSString*)event notification:(UILocalNotification*)notification {if(![[[NSBundle mainBundle]objectForInfoDictionaryKey:@"IKDevelopmentBuild"]boolValue])return;NSDictionary*d=@{@"event":event,@"time":@([[NSDate date]timeIntervalSince1970]),@"state":@([UIApplication sharedApplication].applicationState),@"types":@([UIApplication sharedApplication].currentUserNotificationSettings.types),@"pending":@([UIApplication sharedApplication].scheduledLocalNotifications.count),@"fireDate":@(notification.fireDate?[notification.fireDate timeIntervalSince1970]:0),@"bundle":[[NSBundle mainBundle]bundleIdentifier]?:@""};[[NSJSONSerialization dataWithJSONObject:d options:0 error:NULL]writeToFile:[IKDataDirectory()stringByAppendingPathComponent:[@"notification-"stringByAppendingFormat:@"%@.json",event]]atomically:YES];}
- (void)application:(UIApplication*)app didReceiveLocalNotification:(UILocalNotification*)notification {[self notificationTrace:@"received" notification:notification];self.tabs.selectedIndex=1;}
- (BOOL)application:(UIApplication*)app openURL:(NSURL*)url sourceApplication:(NSString*)source annotation:(id)annotation {[self handleURL:url];return YES;}
- (void)handleURL:(NSURL*)url {
    if(![url.scheme isEqual:@"ikisaku"])return;NSURLComponents*c=[NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];NSMutableDictionary*q=[NSMutableDictionary new];for(NSURLQueryItem*i in c.queryItems)if(i.name&&i.value)q[i.name]=i.value;
    NSDictionary*tabs=@{@"library":@0,@"updates":@1,@"history":@2,@"explore":@3,@"more":@4};NSNumber*index=tabs[url.host];if(index){self.tabs.selectedIndex=index.integerValue;[(UINavigationController*)self.tabs.selectedViewController popToRootViewControllerAnimated:NO];}
    if([url.host isEqual:@"explore"]&&[q[@"section"]isEqual:@"sources"]){UINavigationController*n=self.tabs.viewControllers[3];[(IKExtensionsController*)n.viewControllers.firstObject selectSources];}
    if([url.host isEqual:@"detail"]||[url.host isEqual:@"reader"]){self.tabs.selectedIndex=3;UINavigationController*n=self.tabs.selectedViewController;[n popToRootViewControllerAnimated:NO];NSNumber*mid=@([q[@"id"]longLongValue]);NSDictionary*cached=[[IKStore shared]manga:mid]?:@{@"id":mid,@"title":@"Manga"};IKDetailController*d=[[IKDetailController alloc]initManga:cached];[n pushViewController:d animated:NO];if(q[@"chapter"])[d openChapterID:@([q[@"chapter"]longLongValue])];}
    if([@[@"source",@"filters"]containsObject:url.host]){self.tabs.selectedIndex=3;UINavigationController*n=self.tabs.selectedViewController;[n popToRootViewControllerAnimated:NO];for(NSDictionary*s in [[IKStore shared]installedSources])if([IKString(s[@"sourceId"])isEqual:q[@"id"]]){UIViewController*v=[url.host isEqual:@"filters"]?[[IKFilterController alloc]initSource:s]:[[IKCollectionController alloc]initSource:s];[n pushViewController:v animated:NO];break;}}
    if([url.host isEqual:@"extensions"]){self.tabs.selectedIndex=3;UINavigationController*n=self.tabs.selectedViewController;[n popToRootViewControllerAnimated:NO];[(IKExtensionsController*)n.viewControllers.firstObject selectExtensions];}
    if([url.host isEqual:@"settings"]){self.tabs.selectedIndex=4;UINavigationController*n=self.tabs.selectedViewController;[n popToRootViewControllerAnimated:NO];[n pushViewController:[[IKSettingsController alloc]initConnection] animated:NO];}
    if([url.host isEqual:@"notify-test"])[self sendTestNotification];
    if([url.host isEqual:@"background-check"]&&[[[NSBundle mainBundle]objectForInfoDictionaryKey:@"IKDevelopmentBuild"]boolValue]){double interval=[[NSUserDefaults standardUserDefaults]doubleForKey:@"checkInterval"];[[NSUserDefaults standardUserDefaults]setObject:[NSDate dateWithTimeIntervalSinceNow:-MAX(86400,interval)-1]forKey:@"lastCheck"];NSDate*started=[NSDate date];[self application:[UIApplication sharedApplication]performFetchWithCompletionHandler:^(UIBackgroundFetchResult result){NSDictionary*check=@{@"result":@(result),@"elapsedSeconds":@(-[started timeIntervalSinceNow]),@"complete":@([IKSync shared].complete),@"total":@([IKSync shared].total),@"running":@([IKSync shared].running)};[[NSJSONSerialization dataWithJSONObject:check options:0 error:NULL]writeToFile:[IKDataDirectory()stringByAppendingPathComponent:@"background-check.json"]atomically:YES];}];}
    if(q[@"snapshot"]&&[[[NSBundle mainBundle]objectForInfoDictionaryKey:@"IKDevelopmentBuild"]boolValue]){NSString*name=q[@"snapshot"];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,8*NSEC_PER_SEC),dispatch_get_main_queue(),^{[self snapshot:name];});dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{[self snapshot:[name stringByAppendingString:@"-loaded"]];});}
}
- (void)snapshot:(NSString*)name {
    NSCharacterSet*allowed=[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_"];NSString*safe=[[name componentsSeparatedByCharactersInSet:[allowed invertedSet]]componentsJoinedByString:@""];if(!safe.length)return;
    NSString*folder=[IKDataDirectory()stringByAppendingPathComponent:@"Screenshots"];[[NSFileManager defaultManager]createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:NULL];
    UIGraphicsBeginImageContextWithOptions(self.window.bounds.size,YES,[UIScreen mainScreen].scale);[self.window drawViewHierarchyInRect:self.window.bounds afterScreenUpdates:YES];UIImage*image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();[UIImagePNGRepresentation(image)writeToFile:[folder stringByAppendingPathComponent:[safe stringByAppendingString:@".png"]] atomically:YES];
    task_basic_info_data_t info;mach_msg_type_number_t count=TASK_BASIC_INFO_COUNT;double memory=0;if(task_info(mach_task_self(),TASK_BASIC_INFO,(task_info_t)&info,&count)==KERN_SUCCESS)memory=info.resident_size/1048576.0;
    NSDictionary*layout=@{@"width":@(self.window.bounds.size.width),@"height":@(self.window.bounds.size.height),@"scale":@([UIScreen mainScreen].scale),@"idiom":@([UIDevice currentDevice].userInterfaceIdiom),@"selectedTab":@(self.tabs.selectedIndex),@"residentMB":@(memory),@"notificationTypes":@([UIApplication sharedApplication].currentUserNotificationSettings.types),@"scheduledNotifications":@([UIApplication sharedApplication].scheduledLocalNotifications.count)};[[NSJSONSerialization dataWithJSONObject:layout options:0 error:NULL]writeToFile:[folder stringByAppendingPathComponent:@"layout.json"] atomically:YES];
}
@end
