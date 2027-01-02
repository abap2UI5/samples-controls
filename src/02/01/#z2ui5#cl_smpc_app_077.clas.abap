" @keywords notificationlistgroup notification list group sap.m grouped notifications vbox messagestrip notificationlist flexitemdata button
" @summary A control suitable for grouping notifications.
" @origin sap.m.sample.NotificationListGroup - https://sdk.openui5.org/entity/sap.m.NotificationListGroup/sample/sap.m.sample.NotificationListGroup (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_077 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_077 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ).
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA(view) = /z2ui5/cl_ui5_view_builder=>factory( ).

    DATA(desc_long) = `Lorem ipsum dolor sit amet, consectetur adipiscing elit. Praesent feugiat, turpis vel scelerisque pharetra, tellus odio ` &&
                      `vehicula dolor, nec elementum lectus turpis at nunc. Mauris non elementum orci, ut sollicitudin ligula. Vestibulum in ` &&
                      `ligula imperdiet, posuere tortor id, dictum nunc.`.

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `class`     v = `sapUiBodyBackground sapContrastPlus sapContrast`

        )->ele( `VBox`
            )->a( n = `class` v = `sapUiSmallMargin`

            )->tag( `MessageStrip`
                )->a( n = `enableFormattedText` v = `true`
                )->a( n = `text`                v = `Deprecated as of version 1.153. Use the UI5 Web Components' notifications instead, which are UXC-compliant and can be integrated using ui5-tooling-modules. ` &&
                                                    `See <a href="https://ui5.sap.com/#/topic/1c80793df5bb424091954697fc0b2828" target="_blank">Using Web Components</a> and the ` &&
                                                    `<a href="https://github.com/SAP-samples/uxc-integration" target="_blank">UXC integration sample</a>.`
                )->a( n = `type`                v = `Warning`
                )->a( n = `showIcon`            v = `true`
                )->a( n = `class`               v = `sapUiSmallMarginBottom`

            )->ele( `NotificationList`
                " id added: oList.removeItem( oItem ) needs a target for the wire
                )->a( n = `id` v = `notificationList`
                )->ele( `layoutData`
                    )->tag( `FlexItemData`
                        )->a( n = `maxWidth` v = `600px`

                )->end(

                )->ele( `NotificationListGroup`
                    )->a( n = `id`              v = `notificationGroup1`
                    )->a( n = `title`           v = `Orders`
                    )->a( n = `showCloseButton` v = `true`
                    " onItemClose removes the item from ITS OWN parent and toasts; the
                    " group closes target the list, the nested item closes target their group
                    )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                              t_arg = VALUE #( ( `notificationList` )
                                                                                               ( `removeItem` )
                                                                                               ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                    client->follow_up_action( val   = client->cs_event-control_global
                                                                              t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                               ( `show` )
                                                                                               ( `Item Closed: {0}` )
                                                                                               ( `${$source>/title}` ) ) )
                    )->ele( `buttons`
                        )->tag( `Button`
                            )->a( n = `text`  v = `Accept All`
                            )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )

                    )->end(
                    )->tag( `NotificationListItem`
                        )->a( n = `title`             v = `New order (#2525)`
                        )->a( n = `description`       t = desc_long
                        )->a( n = `showCloseButton`   v = `true`
                        )->a( n = `datetime`          v = `1 hour`
                        )->a( n = `unread`            v = `true`
                        )->a( n = `priority`          v = `None`
                        )->a( n = `close`             v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                    t_arg = VALUE #( ( `notificationGroup1` )
                                                                                                     ( `removeItem` )
                                                                                                     ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                          client->follow_up_action( val   = client->cs_event-control_global
                                                                                    t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                     ( `show` )
                                                                                                     ( `Item Closed: {0}` )
                                                                                                     ( `${$source>/title}` ) ) )
                        )->a( n = `press`             v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorPicture`     v = `sap-icon://car-rental`
                        )->a( n = `authorAvatarColor` v = `Accent8`
                    )->ele( `NotificationListItem`
                        )->a( n = `title`             v = `New order (#2524)`
                        )->a( n = `description`       v = `Aliquam quis varius ligula. In justo lorem, lacinia ac ex at, vulputate dictum turpis. Praesent feugiat, turpis vel scelerisque pharetra, tellus odio vehicula dolor, ` &&
                                                          `nec elementum lectus turpis at nunc.`
                        )->a( n = `showCloseButton`   v = `true`
                        )->a( n = `datetime`          v = `3 days`
                        )->a( n = `unread`            v = `true`
                        )->a( n = `priority`          v = `High`
                        )->a( n = `close`             v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                    t_arg = VALUE #( ( `notificationGroup1` )
                                                                                                     ( `removeItem` )
                                                                                                     ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                          client->follow_up_action( val   = client->cs_event-control_global
                                                                                    t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                     ( `show` )
                                                                                                     ( `Item Closed: {0}` )
                                                                                                     ( `${$source>/title}` ) ) )
                        )->a( n = `press`             v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorInitials`    v = `SF`
                        )->a( n = `authorAvatarColor` v = `Random`
                        )->ele( `buttons`
                            )->tag( `Button`
                                )->a( n = `text`  v = `Accept`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                            )->tag( `Button`
                                )->a( n = `text`  v = `Reject`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                        )->end(
                    )->end(
                    )->ele( `NotificationListItem`
                        )->a( n = `title`             v = `New order (#2523)`
                        )->a( n = `description`       v = `Aliquam quis varius ligula.`
                        )->a( n = `showCloseButton`   v = `false`
                        )->a( n = `unread`            v = `false`
                        )->a( n = `datetime`          v = `3 days`
                        )->a( n = `priority`          v = `High`
                        )->a( n = `close`             v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                    t_arg = VALUE #( ( `notificationGroup1` )
                                                                                                     ( `removeItem` )
                                                                                                     ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                          client->follow_up_action( val   = client->cs_event-control_global
                                                                                    t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                     ( `show` )
                                                                                                     ( `Item Closed: {0}` )
                                                                                                     ( `${$source>/title}` ) ) )
                        )->a( n = `press`             v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorInitials`    v = `YR`
                        )->a( n = `authorAvatarColor` v = `Accent7`
                        )->ele( `buttons`
                            )->tag( `Button`
                                )->a( n = `text`  v = `Accept`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                            )->tag( `Button`
                                )->a( n = `text`  v = `Reject`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                        )->end(
                    )->end(
                )->end(

                )->ele( `NotificationListGroup`
                    )->a( n = `id`              v = `notificationGroup2`
                    )->a( n = `title`           v = `Orders`
                    )->a( n = `showCloseButton` v = `true`
                    )->a( n = `collapsed`       v = `true`
                    )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                              t_arg = VALUE #( ( `notificationList` )
                                                                                               ( `removeItem` )
                                                                                               ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                    client->follow_up_action( val   = client->cs_event-control_global
                                                                              t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                               ( `show` )
                                                                                               ( `Item Closed: {0}` )
                                                                                               ( `${$source>/title}` ) ) )
                    )->ele( `buttons`
                        )->tag( `Button`
                            )->a( n = `text`  v = `Accept All`
                            )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                        )->tag( `Button`
                            )->a( n = `text`  v = `Reject All`
                            )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                    )->end(
                    )->tag( `NotificationListItem`
                        )->a( n = `title`           v = `New order (#2525)`
                        )->a( n = `description`     t = |{ desc_long } |
                        )->a( n = `showCloseButton` v = `true`
                        )->a( n = `datetime`        v = `1 hour`
                        )->a( n = `unread`          v = `true`
                        )->a( n = `priority`        v = `None`
                        )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                  t_arg = VALUE #( ( `notificationGroup2` )
                                                                                                   ( `removeItem` )
                                                                                                   ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                        client->follow_up_action( val   = client->cs_event-control_global
                                                                                  t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                   ( `show` )
                                                                                                   ( `Item Closed: {0}` )
                                                                                                   ( `${$source>/title}` ) ) )
                        )->a( n = `press`           v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorInitials`  v = `BN`
                    )->ele( `NotificationListItem`
                        )->a( n = `title`           v = `New order (#2524)`
                        )->a( n = `description`     v = `Aliquam quis varius ligula. In justo lorem, lacinia ac ex at, vulputate dictum turpis.`
                        )->a( n = `showCloseButton` v = `true`
                        )->a( n = `datetime`        v = `3 days`
                        )->a( n = `unread`          v = `true`
                        )->a( n = `priority`        v = `High`
                        )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                  t_arg = VALUE #( ( `notificationGroup2` )
                                                                                                   ( `removeItem` )
                                                                                                   ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                        client->follow_up_action( val   = client->cs_event-control_global
                                                                                  t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                   ( `show` )
                                                                                                   ( `Item Closed: {0}` )
                                                                                                   ( `${$source>/title}` ) ) )
                        )->a( n = `press`           v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorPicture`   v = `sap-icon://car-rental`
                        )->ele( `buttons`
                            )->tag( `Button`
                                )->a( n = `text`  v = `Accept`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                            )->tag( `Button`
                                )->a( n = `text`  v = `Reject`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                        )->end(
                    )->end(
                    )->ele( `NotificationListItem`
                        )->a( n = `title`             v = `New order (#2523)`
                        )->a( n = `description`       v = `Aliquam quis varius ligula.`
                        )->a( n = `showCloseButton`   v = `false`
                        )->a( n = `unread`            v = `false`
                        )->a( n = `datetime`          v = `3 days`
                        )->a( n = `priority`          v = `High`
                        )->a( n = `close`             v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                    t_arg = VALUE #( ( `notificationGroup2` )
                                                                                                     ( `removeItem` )
                                                                                                     ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                          client->follow_up_action( val   = client->cs_event-control_global
                                                                                    t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                     ( `show` )
                                                                                                     ( `Item Closed: {0}` )
                                                                                                     ( `${$source>/title}` ) ) )
                        )->a( n = `press`             v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorInitials`    v = `YR`
                        )->a( n = `authorAvatarColor` v = `Accent7`
                        )->ele( `buttons`
                            )->tag( `Button`
                                )->a( n = `text`  v = `Accept`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                            )->tag( `Button`
                                )->a( n = `text`  v = `Reject`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                        )->end(
                    )->end(
                )->end(

                )->ele( `NotificationListGroup`
                    )->a( n = `id`              v = `notificationGroup3`
                    )->a( n = `title`           v = `When 'Accept All' is pressed some of the notifications will show an error`
                    )->a( n = `showCloseButton` v = `true`
                    )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                              t_arg = VALUE #( ( `notificationList` )
                                                                                               ( `removeItem` )
                                                                                               ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                    client->follow_up_action( val   = client->cs_event-control_global
                                                                              t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                               ( `show` )
                                                                                               ( `Item Closed: {0}` )
                                                                                               ( `${$source>/title}` ) ) )
                    )->ele( `buttons`
                        " the original onAcceptErrors puts a random error MessageStrip on one item - simplified to the accept toast
                        )->tag( `Button`
                            )->a( n = `text`  v = `Accept All`
                            )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                        )->tag( `Button`
                            )->a( n = `text`  v = `Reject All`
                            )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                    )->end(
                    )->tag( `NotificationListItem`
                        )->a( n = `title`             v = `New order (#2525)`
                        )->a( n = `description`       t = |{ desc_long } |
                        )->a( n = `showCloseButton`   v = `true`
                        )->a( n = `datetime`          v = `1 hour`
                        )->a( n = `unread`            v = `true`
                        )->a( n = `priority`          v = `None`
                        )->a( n = `close`             v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                    t_arg = VALUE #( ( `notificationGroup3` )
                                                                                                     ( `removeItem` )
                                                                                                     ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                          client->follow_up_action( val   = client->cs_event-control_global
                                                                                    t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                     ( `show` )
                                                                                                     ( `Item Closed: {0}` )
                                                                                                     ( `${$source>/title}` ) ) )
                        )->a( n = `press`             v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorPicture`     v = `sap-icon://car-rental`
                        )->a( n = `authorAvatarColor` v = `Accent8`
                    )->ele( `NotificationListItem`
                        )->a( n = `title`             v = `New order (#2524)`
                        )->a( n = `description`       v = `Aliquam quis varius ligula. In justo lorem, lacinia ac ex at, vulputate dictum turpis.`
                        )->a( n = `showCloseButton`   v = `true`
                        )->a( n = `datetime`          v = `3 days`
                        )->a( n = `unread`            v = `true`
                        )->a( n = `priority`          v = `High`
                        )->a( n = `close`             v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                    t_arg = VALUE #( ( `notificationGroup3` )
                                                                                                     ( `removeItem` )
                                                                                                     ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                          client->follow_up_action( val   = client->cs_event-control_global
                                                                                    t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                     ( `show` )
                                                                                                     ( `Item Closed: {0}` )
                                                                                                     ( `${$source>/title}` ) ) )
                        )->a( n = `press`             v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorPicture`     v = `sap-icon://car-rental`
                        )->a( n = `authorAvatarColor` v = `Accent8`
                        )->ele( `buttons`
                            )->tag( `Button`
                                )->a( n = `text`  v = `Accept`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )

                        )->end(
                    )->end(
                    )->ele( `NotificationListItem`
                        )->a( n = `title`           v = `New order (#2523)`
                        )->a( n = `description`     v = `Aliquam quis varius ligula.`
                        )->a( n = `showCloseButton` v = `false`
                        )->a( n = `unread`          v = `false`
                        )->a( n = `datetime`        v = `3 days`
                        )->a( n = `priority`        v = `High`
                        )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                  t_arg = VALUE #( ( `notificationGroup3` )
                                                                                                   ( `removeItem` )
                                                                                                   ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                        client->follow_up_action( val   = client->cs_event-control_global
                                                                                  t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                   ( `show` )
                                                                                                   ( `Item Closed: {0}` )
                                                                                                   ( `${$source>/title}` ) ) )
                        )->a( n = `press`           v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorInitials`  v = `BN`
                        )->ele( `buttons`
                            )->tag( `Button`
                                )->a( n = `text`  v = `Accept`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                            )->tag( `Button`
                                )->a( n = `text`  v = `Reject`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                        )->end(
                    )->end(
                )->end(

                )->ele( `NotificationListGroup`
                    )->a( n = `id`              v = `notificationGroup4`
                    )->a( n = `title`           v = `Group with notifications without footer buttons`
                    )->a( n = `showCloseButton` v = `true`
                    )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                              t_arg = VALUE #( ( `notificationList` )
                                                                                               ( `removeItem` )
                                                                                               ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                    client->follow_up_action( val   = client->cs_event-control_global
                                                                              t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                               ( `show` )
                                                                                               ( `Item Closed: {0}` )
                                                                                               ( `${$source>/title}` ) ) )
                    )->tag( `NotificationListItem`
                        )->a( n = `title`             v = `New order (#2525)`
                        )->a( n = `description`       t = |{ desc_long } |
                        )->a( n = `showCloseButton`   v = `true`
                        )->a( n = `datetime`          v = `1 hour`
                        )->a( n = `unread`            v = `true`
                        )->a( n = `priority`          v = `None`
                        )->a( n = `close`             v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                    t_arg = VALUE #( ( `notificationGroup4` )
                                                                                                     ( `removeItem` )
                                                                                                     ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                          client->follow_up_action( val   = client->cs_event-control_global
                                                                                    t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                     ( `show` )
                                                                                                     ( `Item Closed: {0}` )
                                                                                                     ( `${$source>/title}` ) ) )
                        )->a( n = `press`             v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorPicture`     v = `sap-icon://car-rental`
                        )->a( n = `authorAvatarColor` v = `Accent8`
                    )->ele( `NotificationListItem`
                        )->a( n = `title`           v = `New order (#2524)`
                        )->a( n = `description`     v = `Aliquam quis varius ligula. In justo lorem, lacinia ac ex at, vulputate dictum turpis.`
                        )->a( n = `showCloseButton` v = `true`
                        )->a( n = `datetime`        v = `3 days`
                        )->a( n = `unread`          v = `true`
                        )->a( n = `priority`        v = `High`
                        )->a( n = `close`           v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                  t_arg = VALUE #( ( `notificationGroup4` )
                                                                                                   ( `removeItem` )
                                                                                                   ( `$event.getSource().getId()` ) ) ) && `; ` &&
                                                        client->follow_up_action( val   = client->cs_event-control_global
                                                                                  t_arg = VALUE #( ( `MESSAGE_TOAST` )
                                                                                                   ( `show` )
                                                                                                   ( `Item Closed: {0}` )
                                                                                                   ( `${$source>/title}` ) ) )
                        )->a( n = `press`           v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Item Pressed: {0}` ) ( `${$source>/title}` ) ) )
                        )->a( n = `authorInitials`  v = `BN`
                        )->ele( `buttons`
                            )->tag( `Button`
                                )->a( n = `text`  v = `Accept`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Accept Button Pressed` ) ) )
                            )->tag( `Button`
                                )->a( n = `text`  v = `Reject`
                                )->a( n = `press` v = client->follow_up_action( val = client->cs_event-control_global t_arg = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `Reject Button Pressed` ) ) )

                        )->end(
                    )->end(
                )->end(
            )->end(
        )->end( ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
