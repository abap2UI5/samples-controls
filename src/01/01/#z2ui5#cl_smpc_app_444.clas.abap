" @keywords notificationlistgroup notification list group sap.m maxnumberofnotificationsreached vbox messagestrip flexitemdata button notificationlistitem
" @summary Notification List Group with max number of notifications reached. The group will render the max amount of notificatons, depending on device type allowed and then show a warning messge.
" @origin sap.m.sample.MaxNumberOfNotificationsReached - https://sdk.openui5.org/entity/sap.m.NotificationListGroup/sample/sap.m.sample.MaxNumberOfNotificationsReached (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_444 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_notification,
        id       TYPE i,
        title    TYPE string,
        datetime TYPE string,
        priority TYPE string,
        unread   TYPE abap_bool,
      END OF ty_s_notification.
    TYPES ty_t_notification TYPE STANDARD TABLE OF ty_s_notification WITH DEFAULT KEY.

    DATA t_notifications TYPE ty_t_notification.
    DATA group_visible   TYPE abap_bool VALUE abap_true.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS on_event.
    METHODS notifications_load.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_444 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `class`     v = `sapContrastPlus sapContrast`

        )->ele( `VBox`
            )->a( n = `class` v = `sapUiSmallMargin`

            )->tag( `MessageStrip`
                )->a( n = `enableFormattedText` v = `true`
                )->a( n = `text`                v = `Deprecated as of version 1.153. Use the UI5 Web Components' notifications instead, which are UXC-compliant and can be integrated using ui5-tooling-modules. ` &&
                                                    `See <a href="https://ui5.sap.com/#/topic/1c80793df5bb424091954697fc0b2828" target="_blank">Using Web Components</a> ` &&
                                                    `and the <a href="https://github.com/SAP-samples/uxc-integration" target="_blank">UXC integration sample</a>.`
                )->a( n = `type`                v = `Warning`
                )->a( n = `showIcon`            v = `true`
                )->a( n = `class`               v = `sapUiSmallMarginBottom`

            )->ele( `List`

                )->ele( `layoutData`
                    )->tag( `FlexItemData`
                        )->a( n = `maxWidth` v = `600px`

                )->end(

                " onItemClose removes the group from the List and toasts its title -
                " the group is bound visible instead, the row set stays untouched
                )->ele( `NotificationListGroup`
                    )->a( n = `title`                         v = `Notification Group`
                    )->a( n = `showCloseButton`               v = `true`
                    )->a( n = `collapsed`                     v = `false`
                    )->a( n = `close`                         v = client->_event( `GROUP_CLOSE` )
                    )->a( n = `showEmptyGroup`                v = `true`
                    )->a( n = `enableCollapseButtonWhenEmpty` v = `true`
                    " NOT `b = <field>`: that parameter writes the LITERAL 'true' or
                    " 'false' into the attribute at render time (view_builder->a),
                    " so a field the event handler changes never reaches the
                    " control - none of these apps re-renders after an event
                    " (e2e-caught on app 505, 2026-08-22)
                    )->a( n = `visible`                       v = client->_bind( group_visible )
                    )->a( n = `items`                         v = client->_bind( t_notifications )

                    )->ele( `buttons`
                        )->tag( `Button`
                            )->a( n = `text`  v = `Load notifications`
                            )->a( n = `press` v = client->_event( `LOAD_NOTIFICATIONS` )

                    )->end(

                    " the items the controller creates in _createNotification; each one
                    " destroys itself on close, which here deletes its row
                    )->tag( `NotificationListItem`
                        )->a( n = `title`           v = `{TITLE}`
                        )->a( n = `showCloseButton` v = `true`
                        )->a( n = `datetime`        v = `{DATETIME}`
                        )->a( n = `unread`          v = `{UNREAD}`
                        )->a( n = `priority`        v = `{PRIORITY}`
                        )->a( n = `close`           v = client->_event( val = `ITEM_CLOSE` arg = `${ID}` ) ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.
        DATA temp1 TYPE string_table.
        DATA temp3 TYPE i.
        DATA closed_id LIKE temp3.

    CASE client->get_event( ).

      WHEN `LOAD_NOTIFICATIONS`.
        notifications_load( ).
        " 400 rows is the whole point of this sample, and without this only 100
        " of them render: sap.ui.model.Model's constructor sets iSizeLimit = 100
        " and abap2UI5 leaves it there unless an app asks for more. The original
        " never meets that limit because it does not use a model at all -
        " onLoadNotificationsPress calls addItem( ) 400 times with real control
        " instances, and a size limit applies to a bound aggregation, not to
        " added children. Bound here, so the limit has to be raised explicitly
        " (the app-252 / app-094 idiom).
        CLEAR temp1.
        INSERT `400` INTO TABLE temp1.
        INSERT client->cs_view-main INTO TABLE temp1.
        client->follow_up_action( val   = client->cs_event-set_size_limit
                                  t_arg = temp1 ).

      WHEN `ITEM_CLOSE`.
        temp3 = client->get_event_arg( ).
        closed_id = temp3.
        DELETE t_notifications WHERE id = closed_id.

      WHEN `GROUP_CLOSE`.
        " group_visible is BOUND to the group's visible property, so the
        " automatic model push is the whole update - no view_display( )
        group_visible = abap_false.
        client->message_toast_display( `Item Closed: Notification Group` ).

    ENDCASE.

  ENDMETHOD.


  METHOD notifications_load.
    DATA temp4 TYPE string_table.
    DATA titles LIKE temp4.
    DATA temp6 TYPE string_table.
    DATA times LIKE temp6.
    DATA temp8 TYPE string_table.
    DATA priorities LIKE temp8.
      DATA index LIKE sy-index.
      DATA temp10 TYPE /z2ui5/cl_smpc_app_444=>ty_s_notification.
      FIELD-SYMBOLS <temp1> LIKE LINE OF titles.
      DATA temp2 LIKE sy-tabix.
      FIELD-SYMBOLS <temp3> LIKE LINE OF times.
      DATA temp5 LIKE sy-tabix.
      FIELD-SYMBOLS <temp6> LIKE LINE OF priorities.
      DATA temp7 LIKE sy-tabix.

    " onLoadNotificationsPress fills the group once, with the maximum number of
    " notifications the device takes (400 on desktop, 100 otherwise). The titles,
    " times and priorities are picked at RANDOM there; a backend cannot repeat a
    " client-side Math.random, so the port walks the same three lists in order -
    " same four titles, three times and four priorities, deterministically
    IF t_notifications IS NOT INITIAL.
      RETURN.
    ENDIF.

    CLEAR temp4.
    INSERT `New order request` INTO TABLE temp4.
    INSERT `Your vacation has been approved` INTO TABLE temp4.
    INSERT `New transaction in queue` INTO TABLE temp4.
    INSERT `An new request await your action` INTO TABLE temp4.
    titles = temp4.
    CLEAR temp6.
    INSERT `3 days` INTO TABLE temp6.
    INSERT `5 minutes` INTO TABLE temp6.
    INSERT `1 hour` INTO TABLE temp6.
    times = temp6.
    CLEAR temp8.
    INSERT `None` INTO TABLE temp8.
    INSERT `Low` INTO TABLE temp8.
    INSERT `Medium` INTO TABLE temp8.
    INSERT `High` INTO TABLE temp8.
    priorities = temp8.

    DO 400 TIMES.
      index = sy-index.
      CLEAR temp10.
      temp10-id = index.
      temp2 = sy-tabix.
      READ TABLE titles INDEX index MOD 4 + 1 ASSIGNING <temp1>.
      sy-tabix = temp2.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp10-title = |{ <temp1> } { index }|.
      temp5 = sy-tabix.
      READ TABLE times INDEX index MOD 3 + 1 ASSIGNING <temp3>.
      sy-tabix = temp5.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp10-datetime = <temp3>.
      temp7 = sy-tabix.
      READ TABLE priorities INDEX index MOD 4 + 1 ASSIGNING <temp6>.
      sy-tabix = temp7.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp10-priority = <temp6>.
      temp10-unread = abap_true.
      INSERT temp10
             INTO TABLE t_notifications.
    ENDDO.

  ENDMETHOD.

ENDCLASS.
